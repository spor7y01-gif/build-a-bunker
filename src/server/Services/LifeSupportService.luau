--!strict
-- Keeps every bunker's power, fuel, water, food, air and temperature going while its owner is here, and
-- lets players switch machines and fill the stores. BunkerSystems and LifeSupport hold the rules.
--
-- Clients see Sys_ attributes on a bunker's contents, listed in `publish`, and Status on each machine.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildCost = require(ReplicatedStorage.Shared.Util.BuildCost)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local BunkerSystems = require(ReplicatedStorage.Shared.Util.BunkerSystems)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Guard = require(ReplicatedStorage.Shared.Util.Guard)
local LifeSupport = require(ReplicatedStorage.Shared.Util.LifeSupport)
local LifeSupportConfig = require(ReplicatedStorage.Shared.Config.LifeSupportConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local DisasterState = require(script.Parent.Parent.Disasters.DisasterState)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local ProgressService = require(script.Parent.ProgressService)
local WalletService = require(script.Parent.WalletService)

type Report = BunkerSystems.Report
type Conditions = BunkerSystems.Conditions

-- What a disaster does to a bunker's surroundings, until it stops saying so.
type Strain = { chill: number, airShare: number, untilTime: number }

local STRAIN_SECONDS = 2
-- The same thing is not announced again sooner than this.
local ALERT_AGAIN_SECONDS = 90
local MAX_STEP_SECONDS = 5

local LifeSupportService = { Name = "LifeSupportService" }

local strains: { [number]: Strain } = {}
local lastReports: { [number]: Report } = {}
local alertedAt: { [Player]: { [string]: number } } = {}
local comfortSeconds: { [Player]: number } = {}

local function alert(owner: Player, id: string, text: string)
	local times = alertedAt[owner] or {}
	alertedAt[owner] = times
	local now = os.clock()
	if now >= (times[id] or 0) then
		times[id] = now + ALERT_AGAIN_SECONDS
		NetworkService.notify(owner, "Bad", text)
	end
end

-- Tells the owner about whatever has just gone wrong.
local function announce(owner: Player, report: Report, before: Conditions, after: Conditions)
	if after.tripped and not before.tripped then
		alert(owner, "tripped", "Lightning cut your power! Fuse Boxes prevent this")
	end
	if after.frozen and not before.frozen then
		alert(owner, "frozen", "Your bunker is freezing. Shut a Blast Door or run a Space Heater")
	end
	if after.overheated and not before.overheated then
		alert(owner, "overheated", "Your machines are overheating. Build an Air Chiller")
	end
	if before.charged and not after.charged and report.chargeStorage > 0 then
		alert(owner, "charged", "Your batteries are empty")
	end
	if before.fueled and not after.fueled and report.fuelStorage > 0 then
		alert(owner, "fueled", "Out of fuel. Add Scrap in Menu, Systems")
	end
end

local function peopleIn(): { [number]: { Humanoid } }
	local found: { [number]: { Humanoid } } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not humanoid or humanoid.Health <= 0 then
			continue
		end
		local plotId, cell = PlotService.locate(character:GetPivot().Position)
		local systems = if plotId and cell then PlotService.getSystems(plotId) else nil
		local speed = LifeSupportConfig.normalWalkSpeed
		if plotId and systems then
			found[plotId] = found[plotId] or {}
			table.insert(found[plotId], humanoid)
			if systems.air < LifeSupportConfig.stuffyBelow then
				speed = LifeSupportConfig.stuffyWalkSpeed
			end
		end
		if humanoid.WalkSpeed ~= speed then
			humanoid.WalkSpeed = speed
		end
	end
	return found
end

local function floodedLayer(contents: Folder): number?
	local waterY = contents:GetAttribute("WaterY")
	if type(waterY) ~= "number" then
		return nil
	end
	local cellStuds = GameConfig.cellSizeStuds
	return LifeSupport.floodedLayer((-WorldConfig.surfaceCapStuds - waterY) / cellStuds, cellStuds)
end

local function tenth(value: number): number
	return math.round(value * 10) / 10
end

-- Rounded, so that an attribute is only sent when a player could see the difference.
local function publish(
	contents: Folder,
	report: Report,
	state: LifeSupport.State,
	around: LifeSupport.Surroundings
)
	local airMade, airUsed = LifeSupport.airBalance(report, around)
	local perPerson = around.people
	local values: { [string]: number } = {
		PowerMade = tenth(report.powerMade),
		PowerWanted = tenth(report.powerWanted),
		Charge = tenth(state.charge),
		ChargeStorage = tenth(report.chargeStorage),
		ChargeFlow = tenth(report.chargeFlow),
		Fuel = tenth(state.fuel),
		FuelStorage = tenth(report.fuelStorage),
		Water = tenth(state.water),
		WaterStorage = tenth(report.waterStorage),
		WaterFlow = tenth(
			report.waterMade - report.waterUsed - perPerson * LifeSupportConfig.drinksPerPerson
		),
		Food = tenth(state.food),
		FoodStorage = tenth(report.foodStorage),
		FoodFlow = tenth(report.foodMade - perPerson * LifeSupportConfig.eatsPerPerson),
		Air = math.round(state.air),
		AirMade = tenth(airMade),
		AirUsed = tenth(airUsed),
		Temperature = math.round(state.temperature),
		Integrity = math.round(report.integrity * 100),
		Faults = report.faults,
		Tripped = if state.trippedSeconds > 0 then 1 else 0,
	}
	for name, value in values do
		-- Setting an attribute to the value it has sends nothing.
		contents:SetAttribute(`Sys_{name}`, value)
	end
end

-- People in a stocked bunker recover during a disaster.
local function heal(state: LifeSupport.State, people: { Humanoid }, seconds: number)
	local uses = LifeSupportConfig.healUses * seconds
	for _, humanoid in people do
		if humanoid.Health < humanoid.MaxHealth and state.water >= uses and state.food >= uses then
			state.water -= uses
			state.food -= uses
			humanoid.Health = math.min(
				humanoid.MaxHealth,
				humanoid.Health + LifeSupportConfig.healPerSecond * seconds
			)
		end
	end
end

local function wearMachines(plotId: number, report: Report, isHot: boolean)
	local config = LifeSupportConfig
	local share = config.wearShare * (config.wearEverySeconds / 60)
	if isHot then
		share *= config.hotWearFactor
	end
	for id in report.running do
		local placement = PlotService.getPlacement(plotId, id)
		if placement and PlotService.getCondition(plotId, id) - share > config.wearDownTo then
			local most = BunkerLayout.durability(placement.structureId, placement.tier)
			PlotService.damageStructure(plotId, id, most * share)
		end
	end
end

local function stepBunker(
	plotId: number,
	owner: Player,
	people: { Humanoid },
	seconds: number,
	wearDue: boolean
)
	local report = PlotService.getReport(plotId)
	local state, before = PlotService.getSystems(plotId)
	local contents = PlotService.getContents(plotId)
	if not report or not state or not before or not contents then
		return
	end
	local strain = strains[plotId]
	if strain and os.clock() > strain.untilTime then
		strains[plotId] = nil
		strain = nil :: any
	end
	local around: LifeSupport.Surroundings = {
		people = #people,
		chill = if strain then strain.chill else 0,
		airShare = if strain then strain.airShare else 1,
		floodedLayer = floodedLayer(contents),
	}
	local after = LifeSupport.step(state, report, around, before, seconds)
	announce(owner, report, before, after)
	if state.air < LifeSupportConfig.stuffyBelow then
		alert(owner, "air", "The air is stuffy and slows everyone down. Build a Vent Fan")
	end
	PlotService.setConditions(plotId, after)
	if DisasterState.phase() == "Active" then
		heal(state, people, seconds)
	end
	if wearDue then
		wearMachines(plotId, report, after.hot)
	end

	local current = PlotService.getReport(plotId) or report
	if current ~= lastReports[plotId] then
		lastReports[plotId] = current
		PlotService.publishStatus(plotId, current.status)
		local running = 0
		for _ in current.running do
			running += 1
		end
		ProgressService.raise(owner, "mostRunning", running)
	end
	publish(contents, current, state, around)

	-- Counts only for an owner who is at home.
	local character = owner.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		humanoid
		and table.find(people, humanoid)
		and state.water > 0
		and state.food > 0
		and LifeSupport.isComfortable(state)
	then
		local total = (comfortSeconds[owner] or 0) + seconds
		if total >= 60 then
			total -= 60
			ProgressService.record(owner, "comfortMinutes", 1)
		end
		comfortSeconds[owner] = total
	end
end

-- What digging in this bunker earns, compared with a bare hole.
function LifeSupportService.xpFactor(plotId: number): number
	local state = PlotService.getSystems(plotId)
	return if state then LifeSupport.xpFactor(state) else 1
end

-- Disasters call these through their Context.
function LifeSupportService.strain(plotId: number, chill: number, airShare: number)
	strains[plotId] =
		{ chill = chill, airShare = airShare, untilTime = os.clock() + STRAIN_SECONDS }
end

function LifeSupportService.trip(plotId: number, seconds: number)
	local state = PlotService.getSystems(plotId)
	if state then
		state.trippedSeconds = math.max(state.trippedSeconds, seconds)
	end
end

local function onSwitch(player: Player, plotId: number, placementId: number)
	local off, reason = PlotService.switchMachine(player, plotId, placementId)
	if off == nil then
		NetworkService.notify(player, "Bad", `Can't do that: {reason or "not possible"}`)
	end
end

local function onAddSupply(player: Player, supplyId: string, helpings: number, plotId: number)
	local supply: LifeSupportConfig.Supply? = nil
	for _, entry in LifeSupportConfig.supplies do
		if entry.id == supplyId then
			supply = entry
		end
	end
	local state = PlotService.getSystems(plotId)
	local report = PlotService.getReport(plotId)
	if not supply or not state or not report or not PlotService.canBuild(player, plotId) then
		return
	end
	local stores: { [string]: number } = {
		fuel = report.fuelStorage,
		water = report.waterStorage,
		food = report.foodStorage,
	}
	local added = 0
	for _ = 1, helpings do
		-- One helping may run over a little, but never goes to waste entirely.
		local fits = false
		for store, amount in supply.gives do
			fits = fits or (state :: any)[store] + amount / 2 <= stores[store]
		end
		local cost: BuildCost.Cost = { cash = 0, materials = supply.takes }
		local missing = if fits then WalletService.shortfall(player, cost) else "it is full"
		if missing then
			if added == 0 then
				local text = if fits then missing else "there is no more room for that"
				NetworkService.notify(player, "Bad", `Can't do that: {text}`)
			end
			break
		end
		WalletService.spend(player, cost)
		for store, amount in supply.gives do
			(state :: any)[store] = math.min(stores[store], (state :: any)[store] + amount)
		end
		added += 1
	end
end

function LifeSupportService.Init()
	NetworkService.bind("SwitchMachine", onSwitch)
	NetworkService.bind("AddSupply", onAddSupply)
end

function LifeSupportService.Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		alertedAt[player] = nil
		comfortSeconds[player] = nil
	end)

	task.spawn(function()
		local last = os.clock()
		local wearAt = last + LifeSupportConfig.wearEverySeconds
		while true do
			task.wait(LifeSupportConfig.stepSeconds)
			local now = os.clock()
			-- After a long pause, such as a stopped debugger, nothing jumps ahead.
			local seconds = math.min(now - last, MAX_STEP_SECONDS)
			last = now
			local wearDue = now >= wearAt
			if wearDue then
				wearAt = now + LifeSupportConfig.wearEverySeconds
			end
			local people: { [number]: { Humanoid } } = {}
			Guard.call("find who is where", function()
				people = peopleIn()
			end)
			for _, site in WorldConfig.plots do
				local owner = PlotService.getOwner(site.id)
				if owner then
					-- A mistake in one bunker must not stop the others.
					Guard.call(
						`life support of plot {site.id}`,
						stepBunker,
						site.id,
						owner,
						people[site.id] or {},
						seconds,
						wearDue
					)
				else
					strains[site.id] = nil
					lastReports[site.id] = nil
				end
			end
		end
	end)
end

return LifeSupportService
