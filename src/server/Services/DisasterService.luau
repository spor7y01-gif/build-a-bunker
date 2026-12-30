--!strict
-- Runs disasters for the whole server: waits, warns, lets one happen, helps players recover and pays
-- them. What a disaster does is in its own module in src/server/Disasters, and its numbers are in
-- DisasterCatalog. The server alone decides who is hurt, what breaks and who survived.
--
-- Clients see DisasterState, and attributes on their own Player: Shelter (Surface, Exposed or Sealed),
-- DisasterStatus (Protected for new players, Down for those waiting for help, Out for those knocked out,
-- otherwise nil), Checks (which things on the checklist their bunker has), Warmth and HardMode.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DisasterCatalog = require(ReplicatedStorage.Shared.Config.DisasterCatalog)
local DisasterConfig = require(ReplicatedStorage.Shared.Config.DisasterConfig)
local ContestCatalog = require(ReplicatedStorage.Shared.Config.ContestCatalog)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local SocialConfig = require(ReplicatedStorage.Shared.Config.SocialConfig)
local BunkerChecks = require(ReplicatedStorage.Shared.Util.BunkerChecks)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local DisasterRules = require(ReplicatedStorage.Shared.Util.DisasterRules)
local Guard = require(ReplicatedStorage.Shared.Util.Guard)
local LifeSupport = require(ReplicatedStorage.Shared.Util.LifeSupport)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Progression = require(ReplicatedStorage.Shared.Util.Progression)
local Context = require(script.Parent.Parent.Disasters.Context)
local DisasterState = require(script.Parent.Parent.Disasters.DisasterState)
local LifeSupportService = require(script.Parent.LifeSupportService)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local ProgressService = require(script.Parent.ProgressService)
local RescueService = require(script.Parent.RescueService)
local RubbleService = require(script.Parent.RubbleService)
local VisitService = require(script.Parent.VisitService)

type Disaster = DisasterCatalog.Disaster

-- One player's part in one disaster.
type Entry = {
	player: Player,
	protected: boolean, -- New here. Nothing hurts them or their bunker.
	out: boolean, -- Knocked out. Nothing hurts them any more.
	seconds: number,
	shelteredSeconds: number,
	damageTaken: number,
	hard: boolean, -- Chose hard mode before it began.
	downs: number, -- How often they went down.
	safeUntil: number, -- After being helped up.
	rescues: number,
	company: { [Player]: number }, -- Seconds spent in the same bunker as somebody.
}

-- What happened to one bunker, by its owner.
type Toll = { damaged: { [number]: boolean }, broken: number }

export type Timing = { preparation: number, active: number, recovery: number }

local FLAT = Vector3.new(1, 0, 1)
-- Above the ground by less than this counts as hit by something that lands there.
local STRIKE_HEIGHT_STUDS = 24
local WAIT_STEP_SECONDS = 0.5

local DisasterService = { Name = "DisasterService" }

local modules: { [string]: Context.Module } = {}
local entries: { [Player]: Entry } = {}
local tolls: { [Player]: Toll } = {}
local requested: { disaster: Disaster, timing: Timing? }? = nil
local lastId: string? = nil
local hardMode: { [Player]: boolean } = {}
local endListeners: { (player: Player, result: any) -> () } = {}

-- Calls `listener` with how it went, once for each player who took part.
function DisasterService.onEnded(listener: (player: Player, result: any) -> ())
	table.insert(endListeners, listener)
end

local function living(player: Player): (Model?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and character.Parent and humanoid and humanoid.Health > 0 then
		return character, humanoid
	end
	return nil, nil
end

local function isProtected(player: Player): boolean
	return ProgressService.getSecondsPlayed(player) < GameConfig.newPlayerDisasterGraceSeconds
end

local function difficultyOf(player: Player): number
	local entry = entries[player]
	return DisasterRules.difficulty(
		ProgressService.getBunkerTier(player),
		ProgressService.getLevel(player)
	) * (if entry and entry.hard then ContestCatalog.hardFactor else 1)
end

local function place(player: Player): (Vector3?, string, number?, Vector3?)
	local character = living(player)
	if not character then
		return nil, "Surface", nil, nil
	end
	local position = character:GetPivot().Position
	local plotId, cell = PlotService.locate(position)
	if not plotId or not cell then
		return position, "Surface", plotId, nil
	end
	local report = PlotService.getReport(plotId)
	local sealed = report ~= nil and report.isSealed(cell.X, cell.Y, cell.Z)
	return position, if sealed then "Sealed" else "Exposed", plotId, cell
end

-- Tells each player where they stand and what their bunker still needs.
local function publishPlayers(disaster: Disaster)
	for _, player in Players:GetPlayers() do
		local entry = entries[player]
		local _, shelter = place(player)
		player:SetAttribute("Shelter", shelter)
		player:SetAttribute(
			"DisasterStatus",
			if entry and entry.out
				then "Out"
				elseif RescueService.isDown(player) then "Down"
				elseif if entry then entry.protected else isProtected(player) then "Protected"
				else nil
		)
		local plotId = PlotService.getPlotId(player)
		local report = if plotId then PlotService.getReport(plotId) else nil
		local met: { string } = {}
		if report then
			for _, check in disaster.checks do
				if BunkerChecks[check.id](report) then
					table.insert(met, check.id)
				end
			end
		end
		player:SetAttribute("Checks", table.concat(met, ","))
	end
end

local function clearPlayers()
	for _, player in Players:GetPlayers() do
		for _, name in { "Shelter", "DisasterStatus", "Checks", "Warmth" } do
			player:SetAttribute(name, nil)
		end
	end
end

-- Whether anybody who can still walk is near enough to help this player up.
local function hasHelper(player: Player): boolean
	local position, _, plotId, cell = place(player)
	for other, entry in entries do
		if other ~= player and not entry.out and not RescueService.isDown(other) then
			local there, _, otherPlot, otherCell = place(other)
			if position and there then
				local together = cell ~= nil and otherCell ~= nil and plotId == otherPlot
				if together or (position - there).Magnitude <= SocialConfig.rescueNearStuds then
					return true
				end
			end
		end
	end
	return false
end

local function onHelped(rescuer: Player, player: Player)
	local helped, helper = entries[player], entries[rescuer]
	if helped then
		helped.safeUntil = os.clock() + SocialConfig.rescuedSafeSeconds
	end
	NetworkService.notify(player, "Good", `{rescuer.DisplayName} helped you up!`)
	-- Only so many count, so that two players gain nothing by taking turns.
	if helper and helper.rescues < SocialConfig.mostRescueRewards then
		helper.rescues += 1
		local reward = SocialConfig.rescueReward
		ProgressService.reward(rescuer, reward)
		ProgressService.record(rescuer, "rescues", 1)
		NetworkService.notify(
			rescuer,
			"Good",
			`You helped {player.DisplayName} up: +${reward.cash} and {reward.xp} XP`
		)
	else
		NetworkService.notify(rescuer, "Good", `You helped {player.DisplayName} up`)
	end
end

-- Someone who is dead, or whose character is gone, takes no further part.
local function noticeKnockouts()
	for player, entry in entries do
		if not entry.out and not living(player) then
			entry.out = true
			NetworkService.notify(
				player,
				"Bad",
				if entry.protected
					then "You can watch the rest from anywhere"
					else "Knocked out! Nothing can hurt you until this is over"
			)
		end
	end
end

local function makeContext(disaster: Disaster, isRunning: () -> boolean): Context.Context
	local function after(seconds: number, run: () -> ())
		task.delay(seconds, function()
			if isRunning() then
				run()
			end
		end)
	end

	local function survivors(): { Context.Survivor }
		local list: { Context.Survivor } = {}
		for player, entry in entries do
			local position, shelter, plotId, cell = place(player)
			if position and not entry.out and not entry.protected then
				table.insert(list, {
					player = player,
					position = position,
					shelter = shelter :: any,
					plotId = plotId,
					cell = cell,
					report = if plotId and cell then PlotService.getReport(plotId) else nil,
					difficulty = difficultyOf(player),
				})
			end
		end
		return list
	end

	local function bunkers(): { Context.Bunker }
		local list: { Context.Bunker } = {}
		for player, entry in entries do
			local plotId = PlotService.getPlotId(player)
			local report = if plotId then PlotService.getReport(plotId) else nil
			if plotId and report and not entry.protected then
				table.insert(list, {
					plotId = plotId,
					owner = player,
					difficulty = difficultyOf(player),
					report = report,
					placements = PlotService.getPlacements(plotId),
				})
			end
		end
		return list
	end

	local function hurt(survivor: Context.Survivor, amount: number)
		local entry = entries[survivor.player]
		local _, humanoid = living(survivor.player)
		if not entry or RescueService.isDown(survivor.player) or os.clock() < entry.safeUntil then
			return
		end
		if humanoid and not entry.out and not entry.protected and amount > 0 then
			local before = humanoid.Health
			local loss = amount * survivor.difficulty
			if
				loss >= before
				and entry.downs < SocialConfig.mostRescuesEach
				and hasHelper(survivor.player)
				and RescueService.down(survivor.player)
			then
				entry.downs += 1
			else
				humanoid:TakeDamage(loss)
			end
			entry.damageTaken += before - humanoid.Health
		end
	end

	local function damage(bunker: Context.Bunker, placement: BunkerLayout.Placement, amount: number)
		local toll = tolls[bunker.owner]
		local structure = BunkerLayout.structure(placement.structureId)
		local share = if structure
			then DisasterRules.vulnerability(disaster.damageKind, structure.category)
			else 0
		-- The plot may have a new owner by the time something lands.
		if not toll or share <= 0 or PlotService.getOwner(bunker.plotId) ~= bunker.owner then
			return
		end
		toll.damaged[placement.id] = true
		local total = amount
			* share
			* bunker.difficulty
			* LifeSupport.damageFactor(bunker.report.integrity)
		if PlotService.damageStructure(bunker.plotId, placement.id, total) then
			toll.broken += 1
		end
	end

	local function strain(bunker: Context.Bunker, chill: number, airShare: number)
		if PlotService.getOwner(bunker.plotId) == bunker.owner then
			LifeSupportService.strain(bunker.plotId, chill * bunker.difficulty, airShare)
		end
	end

	local function trip(bunker: Context.Bunker, seconds: number)
		if PlotService.getOwner(bunker.plotId) == bunker.owner then
			LifeSupportService.trip(bunker.plotId, seconds)
		end
	end

	local function show(kind: string, ...: any)
		NetworkService.tellAll("DisasterEffect", kind, ...)
	end

	local function strike(what: Context.Strike)
		local landsAt = Workspace:GetServerTimeNow() + what.warningSeconds
		show("Strike", what.style, what.position, what.radius, landsAt)
		after(what.warningSeconds, function()
			for _, survivor in survivors() do
				local offset = survivor.position - what.position
				local distance = (offset * FLAT).Magnitude
				if
					survivor.shelter == "Surface"
					and distance <= what.radius
					and offset.Y < STRIKE_HEIGHT_STUDS
				then
					hurt(survivor, what.damage * (1 - 0.5 * distance / what.radius))
				end
			end
			if what.landed then
				what.landed()
			end
		end)
	end

	local function dropRock(
		bunker: Context.Bunker,
		cell: Vector3,
		warningSeconds: number,
		amount: number
	)
		local landsAt = Workspace:GetServerTimeNow() + warningSeconds
		show(
			"Rockfall",
			PlotSpace.cellFrame(bunker.plotId, cell.X, cell.Y, cell.Z).Position,
			landsAt
		)
		after(warningSeconds, function()
			for _, survivor in survivors() do
				if survivor.plotId == bunker.plotId and survivor.cell == cell then
					hurt(survivor, amount)
				end
			end
			if PlotService.getOwner(bunker.plotId) == bunker.owner then
				RubbleService.drop(bunker.plotId, cell.X, cell.Y, cell.Z)
			end
		end)
	end

	return {
		disaster = disaster,
		tuning = disaster.tuning,
		random = Random.new(),
		survivors = survivors,
		bunkers = bunkers,
		hurt = hurt,
		damage = damage,
		strain = strain,
		trip = trip,
		strike = strike,
		dropRock = dropRock,
		show = show,
		after = after,
	}
end

-- Everyone who made it and spent enough of the disaster in the same bunker as this player.
local function companionsOf(entry: Entry): { Player }
	local list: { Player } = {}
	for other, seconds in entry.company do
		local theirs = entries[other]
		if
			theirs
			and not theirs.out
			and other.Parent
			and seconds >= entry.seconds * SocialConfig.companionFrom
		then
			table.insert(list, other)
		end
	end
	return list
end

-- Pays one player who took part, counts it, and tells them how it went. `names` are those who made it, out of
-- `took` who took part.
local function settleOne(
	disaster: Disaster,
	player: Player,
	entry: Entry,
	names: { string },
	took: number
)
	local toll = tolls[player]
	local sheltered = entry.seconds > 0
		and entry.shelteredSeconds / entry.seconds >= DisasterConfig.shelteredFrom
	local result = {
		disasterId = disaster.id,
		survived = not entry.out,
		protected = entry.protected,
		sheltered = sheltered,
		intact = toll.broken == 0 and PlotService.getPlotId(player) ~= nil,
		damaged = 0,
		broken = toll.broken,
		rewardText = nil :: string?,
		hard = entry.hard,
		rescues = entry.rescues,
		companions = {} :: { string },
		everyone = took > 1 and #names == took,
		firstTime = false,
		survivors = names,
		players = took,
	}
	for _ in toll.damaged do
		result.damaged += 1
	end
	local companions = companionsOf(entry)
	local withFriend = false
	for _, other in companions do
		table.insert(result.companions, other.DisplayName)
		withFriend = withFriend or VisitService.areFriends(player, other)
	end
	if ProgressService.getStat(player, `seen_{disaster.id}`) == 0 then
		result.firstTime = true
		ProgressService.record(player, `seen_{disaster.id}`, 1)
		ProgressService.record(player, "disastersSeen", 1)
	end
	-- Being out of reach is no feat, so new players earn this only by taking shelter.
	if not entry.protected or (sheltered and not entry.out) then
		local reward = DisasterRules.reward(disaster, difficultyOf(player), {
			survived = result.survived,
			sheltered = sheltered,
			intact = result.intact,
			together = DisasterRules.togetherShare(#companions, withFriend, result.everyone),
		})
		ProgressService.reward(player, reward)
		local paid = Progression.costText({ cash = reward.cash, materials = reward.materials })
		result.rewardText = `{paid} and {reward.xp} XP`
		if result.survived then
			ProgressService.record(player, "disastersSurvived", 1)
			ProgressService.record(player, `survived_{disaster.id}`, 1)
			if result.intact then
				ProgressService.record(player, "disastersIntact", 1)
				ProgressService.record(player, `intact_{disaster.id}`, 1)
			end
			if entry.hard then
				ProgressService.record(player, "hardSurvived", 1)
			end
			if #companions > 0 then
				ProgressService.record(player, "coopSurvivals", 1)
			end
		end
	end
	NetworkService.tell(player, "DisasterResult", result)
	for _, listener in endListeners do
		Guard.call("tell how a disaster went", listener, player, result)
	end
end

-- Pays everyone who took part.
local function settle(disaster: Disaster)
	local names: { string } = {}
	local took = 0
	for player, entry in entries do
		if player.Parent then
			took += 1
			if not entry.out then
				table.insert(names, player.DisplayName)
			end
		end
	end
	table.sort(names)

	for player, entry in table.clone(entries) do
		if player.Parent then
			-- A mistake with one player must not cost the others their reward.
			Guard.call(`settle with {player.Name}`, settleOne, disaster, player, entry, names, took)
		end
	end
end

-- Calls `step` until the time is up.
local function through(seconds: number, step: (deltaTime: number, elapsed: number) -> ())
	local started = os.clock()
	local last = started
	while true do
		local now = os.clock()
		if now - started >= seconds then
			return
		end
		step(now - last, now - started)
		last = now
		task.wait(DisasterConfig.stepSeconds)
	end
end

-- Notes who is still in, who is under shelter and who shares a bunker.
local function countShelter(deltaTime: number)
	noticeKnockouts()
	local under: { [Player]: number } = {}
	for player, entry in entries do
		if not entry.out then
			local _, shelter, plotId, cell = place(player)
			entry.seconds += deltaTime
			entry.shelteredSeconds += if shelter ~= "Surface" then deltaTime else 0
			under[player] = if plotId and cell then plotId else nil
		end
	end
	for player, plotId in under do
		local company = entries[player].company
		for other, otherPlot in under do
			if other ~= player and plotId == otherPlot then
				company[other] = (company[other] or 0) + deltaTime
			end
		end
	end
end

local function run(disaster: Disaster, timing: Timing)
	lastId = disaster.id
	local module = modules[disaster.id]
	print(`[DisasterService] {disaster.displayName} is coming`)

	-- A mistake in one disaster must not stop the next one, or keep players from their reward.
	local function guard(name: string, call: () -> ())
		Guard.call(`{disaster.id}.{name}`, call)
	end

	DisasterState.set("Preparation", disaster.id, timing.preparation)
	through(timing.preparation, function()
		guard("Prepare", function()
			publishPlayers(disaster)
		end)
	end)

	-- Whoever joins from here on only watches.
	table.clear(entries)
	table.clear(tolls)
	for _, player in Players:GetPlayers() do
		if living(player) then
			entries[player] = {
				player = player,
				protected = isProtected(player),
				out = false,
				seconds = 0,
				shelteredSeconds = 0,
				damageTaken = 0,
				hard = hardMode[player] == true and not isProtected(player),
				downs = 0,
				safeUntil = 0,
				rescues = 0,
				company = {},
			}
			tolls[player] = { damaged = {}, broken = 0 }
		end
	end

	local running = true
	local context = makeContext(disaster, function(): boolean
		return running
	end)
	DisasterState.set("Active", disaster.id, timing.active)
	guard("Start", function()
		module.Start(context)
	end)
	through(timing.active, function(deltaTime: number)
		guard("Count", function()
			countShelter(deltaTime)
		end)
		guard("Step", function()
			module.Step(context, deltaTime)
		end)
		guard("Publish", function()
			publishPlayers(disaster)
		end)
	end)
	guard("Count", noticeKnockouts)
	-- Whoever is still waiting for help made it.
	for player in entries do
		RescueService.release(player)
	end

	DisasterState.set("Recovery", disaster.id, timing.recovery)
	guard("Result", function()
		settle(disaster)
	end)
	through(timing.recovery, function(_, elapsed: number)
		guard("Recover", function()
			module.Recover(context, elapsed / timing.recovery)
		end)
	end)
	guard("Finish", function()
		running = false
		module.Finish(context)
	end)
end

-- After a disaster, also one that stopped early.
local function cleanUp()
	for player in table.clone(entries) do
		RescueService.release(player)
	end
	table.clear(entries)
	table.clear(tolls)
	clearPlayers()
end

-- Starts one now, for tests and for trying things out. Returns false while another is on.
function DisasterService.request(disasterId: string, timing: Timing?): boolean
	local disaster = DisasterRules.get(disasterId)
	if not disaster or requested or DisasterState.phase() ~= "Calm" then
		return false
	end
	requested = { disaster = disaster, timing = timing }
	return true
end

local function highestLevel(): number
	local level = 1
	for _, player in Players:GetPlayers() do
		level = math.max(level, ProgressService.getLevel(player))
	end
	return level
end

-- The calm between two disasters. An empty server waits.
local function waitForNext(): (Disaster, Timing?)
	local interval = GameConfig.disasterIntervalSeconds
	local left = math.random(interval.min, interval.max)
	local announced = false
	while true do
		local wanted = requested
		if wanted then
			requested = nil
			return wanted.disaster, wanted.timing
		end
		if #Players:GetPlayers() == 0 then
			if announced then
				DisasterState.set("Calm")
				announced = false
			end
		elseif not announced then
			DisasterState.set("Calm", nil, left)
			announced = true
		end
		if left <= 0 then
			return DisasterRules.choose(highestLevel(), lastId, math.random()), nil
		end
		local waited = task.wait(WAIT_STEP_SECONDS)
		left -= if announced then waited else 0
	end
end

function DisasterService.Init()
	for _, disaster in DisasterCatalog do
		local module = script.Parent.Parent.Disasters:FindFirstChild(disaster.id)
		assert(module and module:IsA("ModuleScript"), `no module for disaster {disaster.id}`)
		modules[disaster.id] = (require)(module) :: Context.Module
	end
	DisasterState.publish()
	RescueService.setHelped(onHelped)
	-- Counts from the next disaster on, and only for the player who chose it and their own bunker.
	NetworkService.bind("SetHardMode", function(player: Player, on: boolean)
		if on and isProtected(player) then
			return NetworkService.notify(
				player,
				"Bad",
				"Play a little longer before you try hard mode"
			)
		end
		hardMode[player] = if on then true else nil
		player:SetAttribute("HardMode", if on then true else nil)
	end)
end

function DisasterService.Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		entries[player] = nil
		tolls[player] = nil
		hardMode[player] = nil
	end)

	-- To try one in Studio, run this from the server's command bar:
	--   workspace:SetAttribute("StartDisaster", "Blizzard")
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("StartDisaster"):Connect(function()
			local id = Workspace:GetAttribute("StartDisaster")
			if type(id) == "string" then
				Workspace:SetAttribute("StartDisaster", nil)
				if not DisasterService.request(id) then
					warn(`[DisasterService] cannot start "{id}" now`)
				end
			end
		end)
	end

	task.spawn(function()
		while true do
			local disaster, timing = waitForNext()
			-- Whatever goes wrong in one disaster, there must be a next one.
			Guard.call(`run {disaster.id}`, run, disaster, timing or {
				preparation = disaster.preparationSeconds,
				active = disaster.activeSeconds,
				recovery = disaster.recoverySeconds,
			})
			Guard.call("clean up after a disaster", cleanUp)
		end
	end)
end

return DisasterService
