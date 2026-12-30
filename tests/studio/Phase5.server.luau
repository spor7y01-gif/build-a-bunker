--!strict
-- Machines, stores and what disasters do to them, with real clients. Only in the place built from
-- test.project.json. Start it from the Studio command bar:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "Phase5"))
-- It takes about four minutes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local LifeSupportConfig = require(ReplicatedStorage.Shared.Config.LifeSupportConfig)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Server = ServerScriptService.Server
local DisasterService = require(Server.Services.DisasterService)
local PlotService = require(Server.Services.PlotService)
local ProgressService = require(Server.Services.ProgressService)
local SessionService = require(Server.Services.SessionService)
local WalletService = require(Server.Services.WalletService)
local Harness = require(script.Parent.Harness)

local check = Harness.check
local waitFor = Harness.waitFor
local command = Harness.command

local function dataOf(player: Player): any
	return SessionService.getData(player)
end

local function humanoidOf(player: Player): Humanoid
	return (player.Character :: any).Humanoid
end

local function goToCell(player: Player, plotId: number, x: number, y: number, z: number)
	(player.Character :: Model):PivotTo(PlotSpace.cellFrame(plotId, x, y, z))
end

local function modelOf(plotId: number, id: number): Model?
	for _, model in (PlotService.getContents(plotId) :: any).Structures:GetChildren() do
		if model:GetAttribute("PlacementId") == id then
			return model
		end
	end
	return nil
end

local function newest(plotId: number): number
	local list = PlotService.getPlacements(plotId)
	return list[#list].id
end

-- Whether a machine shows this status within a few seconds, and what it shows instead.
local function shows(plotId: number, id: number, status: string, seconds: number?): (boolean, any)
	local ok = waitFor(seconds or 4, function()
		local model = modelOf(plotId, id)
		return model ~= nil and model:GetAttribute("Status") == status
	end)
	local model = modelOf(plotId, id)
	return ok, if model then model:GetAttribute("Status") else "gone"
end

local function begin(id: string, active: number)
	check(
		`{id} starts`,
		waitFor(10, function()
			return DisasterService.request(id, { preparation = 3, active = active, recovery = 3 })
		end)
	)
	waitFor(12, function()
		return ReplicatedStorage.Disaster:GetAttribute("Phase") == "Active"
	end)
end

local function calm()
	waitFor(90, function()
		return ReplicatedStorage.Disaster:GetAttribute("Phase") == "Calm"
	end)
end

local function run()
	local a, b, c = table.unpack(Harness.waitForPlayers(3))
	check(
		"everyone is ready",
		waitFor(60, function()
			for _, player in { a, b, c } do
				if not SessionService.isReady(player) or not Harness.position(player) then
					return false
				end
			end
			return true
		end)
	)
	local plot = PlotService.getPlotId(a) :: number
	local contents = PlotService.getContents(plot) :: Folder
	local state = assert(PlotService.getSystems(plot))
	local function reading(name: string): number
		return contents:GetAttribute(`Sys_{name}`) :: number? or -1
	end
	local function supply(id: string, helpings: number, player: Player)
		command(player, "AddSupply", id, helpings, plot)
	end

	check(
		"a new bunker breathes and is stocked",
		waitFor(4, function()
			return reading("Air") == 100 and reading("Water") > 9 and reading("Integrity") == 100
		end),
		reading("Air")
	)
	check("and has no faults", reading("Faults") == 0)

	-- A new bunker cannot have machines yet.
	WalletService.grant(a, {
		cash = 100000,
		materials = { Scrap = 60, Metal = 40, Wood = 20, Supplies = 20, Stone = 20 },
	})
	goToCell(a, plot, 7, 1, 7)
	task.wait(1)
	local count = PlotService.countStructures(plot)
	command(a, "PlaceStructure", "VentFan", plot, 6, 1, 6, 0)
	check("machines are locked in a Dugout", PlotService.countStructures(plot) == count)
	dataOf(a).bunkers[1].tier = 3
	dataOf(a).stats.secondsPlayed = 5000
	dataOf(b).stats.secondsPlayed = 5000
	ProgressService.addXp(a, 3000)
	ProgressService.raise(a, "deepestLayer", 13)
	-- What a tier-up does, without paying for it.
	ProgressService.open(a, dataOf(a))

	-- Room for machines beside the dig site.
	-- Outward from the dig site, because only what touches an open cell can be dug.
	local missing = 0
	for _, x in { 7, 6, 5, 4, 3, 2, 8, 9, 10, 11, 12 } do
		for z = 10, 13 do
			PlotService.dig(a, plot, x, 1, z)
			missing += if PlotService.isOpen(plot, x, 1, z) then 0 else 1
		end
	end
	check("the machine room is dug", missing == 0, missing)
	goToCell(a, plot, 7, 1, 11)
	task.wait(1)

	local function place(id: string, x: number, z: number): number
		-- Within reach, but not in the way.
		goToCell(a, plot, if x < 7 then x + 3 else x - 3, 1, 11)
		task.wait(0.5)
		local before = PlotService.countStructures(plot)
		command(a, "PlaceStructure", id, plot, x, 1, z, 0)
		check(`{id} is built`, PlotService.countStructures(plot) == before + 1)
		return newest(plot)
	end

	-- Power
	local fan = place("VentFan", 6, 12)
	check("a fan alone has no power", shows(plot, fan, "NoPower"))
	check(
		"which counts as a fault",
		waitFor(3, function()
			return reading("Faults") == 1
		end)
	)
	local crank = place("HandCrankGenerator", 7, 13)
	check("a generator starts it", shows(plot, fan, "Running"))
	local heater = place("SpaceHeater", 8, 12)
	local pump = place("SumpPump", 9, 12)
	check("too many machines overload it", shows(plot, pump, "Overloaded"))
	check("and the older ones keep running", shows(plot, heater, "Running"))
	command(a, "SwitchMachine", plot, heater)
	check("switching one off is shown", shows(plot, heater, "Off"))
	check("and frees its power", shows(plot, pump, "Running"))
	command(b, "SwitchMachine", plot, heater)
	check("a visitor cannot switch it", shows(plot, heater, "Off"))
	command(a, "SwitchMachine", plot, heater)
	check("the owner can switch it back", shows(plot, heater, "Running"))
	command(a, "UpgradeStructure", plot, crank)
	check(
		"a better generator carries everything",
		shows(plot, pump, "Running"),
		reading("PowerMade")
	)
	check("an upgrade is counted", dataOf(a).stats.bestMachine == 2)
	local upgraded = PlotService.getPlacement(plot, crank) :: any
	check("and saved as a tier", upgraded.tier == 2)
	command(a, "UndoBuild")
	check("undoing it gives the old one back", shows(plot, pump, "Overloaded"))
	command(a, "UpgradeStructure", plot, crank)

	local far = place("VentFan", 2, 13)
	check("near enough to the generator", shows(plot, far, "Overloaded"))
	goToCell(a, plot, 5, 1, 11)
	command(a, "SwitchMachine", plot, heater)
	check("and runs when there is power", shows(plot, far, "Running"))
	command(a, "SellStructure", plot, far)

	-- Batteries and fuel
	local battery = place("BatteryBank", 10, 12)
	check("an empty battery says so", shows(plot, battery, "Empty"))
	state.charge = 20
	check("and a charged one runs", shows(plot, battery, "Running"))
	local burner = place("ScrapBurner", 11, 12)
	check("a burner needs fuel", shows(plot, burner, "NoFuel"))
	local scrap = dataOf(a).backpack.Scrap
	supply("Fuel", 2, b)
	check("a visitor cannot spend for the owner", dataOf(a).backpack.Scrap == scrap)
	supply("Fuel", 3, a)
	check("the owner adds some", shows(plot, burner, "Running"), state.fuel)
	-- Running a fifth machine is an achievement that pays 5 Scrap.
	local paid = scrap - dataOf(a).backpack.Scrap
	check("and pays for it", paid == 3 or paid == -2, paid)
	for _ = 1, 3 do
		supply("Fuel", 5, a)
	end
	scrap = dataOf(a).backpack.Scrap
	supply("Fuel", 5, a)
	check("a full store takes no more", dataOf(a).backpack.Scrap == scrap, state.fuel)
	check("and never overflows", state.fuel <= reading("FuelStorage"))
	check(
		"spare power fills the battery",
		waitFor(8, function()
			return reading("ChargeFlow") > 0
		end),
		reading("ChargeFlow")
	)

	-- Water and food
	local purifier = place("WaterPurifier", 2, 11)
	place("MushroomFarm", 4, 10)
	place("WaterTank", 12, 12)
	place("FoodLocker", 12, 13)
	check(
		"tanks add room",
		waitFor(3, function()
			return reading("WaterStorage") == 80 and reading("FoodStorage") == 80
		end)
	)
	local food = state.food
	check(
		"the farm feeds the locker",
		waitFor(20, function()
			return state.food > food
		end)
	)
	supply("Rations", 1, a)
	check("supplies add water and food", state.water > 15 and state.food > food + 5)

	-- Disasters
	begin("Thunderstorm", 25)
	check("a surge cuts the power", shows(plot, purifier, "Tripped", 22))
	check(
		"which comes back",
		waitFor(20, function()
			return reading("Tripped") == 0
		end)
	)
	calm()
	WalletService.grant(a, { cash = 20000, materials = {} })
	command(a, "RepairAll")

	-- The heat of a burner would keep the pipes from freezing.
	command(a, "SwitchMachine", plot, burner)
	begin("Blizzard", 45)
	humanoidOf(a).Health = 50
	check(
		"a stocked bunker heals",
		waitFor(8, function()
			return humanoidOf(a).Health >= 60
		end),
		humanoidOf(a).Health
	)
	check(
		"it gets cold",
		waitFor(35, function()
			return reading("Temperature") < LifeSupportConfig.coldBelow
		end),
		reading("Temperature")
	)
	check("and pipes freeze", shows(plot, purifier, "Frozen", 30))
	command(a, "SwitchMachine", plot, heater)
	calm()
	command(a, "SwitchMachine", plot, burner)
	command(a, "RepairAll")
	check("they thaw afterwards", shows(plot, purifier, "Running", 45))
	check(
		"and it is comfortable again",
		waitFor(40, function()
			local degrees = reading("Temperature")
			return degrees >= LifeSupportConfig.comfortTemperature
				and degrees < LifeSupportConfig.hotFrom
		end),
		reading("Temperature")
	)

	-- Air
	state.air = 0
	check(
		"stuffy air slows people down",
		waitFor(3, function()
			return humanoidOf(a).WalkSpeed == LifeSupportConfig.stuffyWalkSpeed
		end)
	)
	check("and hurts nobody", humanoidOf(a).Health > 0)
	check(
		"fresh air helps",
		waitFor(40, function()
			return humanoidOf(a).WalkSpeed == LifeSupportConfig.normalWalkSpeed
		end),
		reading("Air")
	)

	-- Breaking and mending
	PlotService.damageStructure(plot, crank, 9999)
	check("a ruined generator is broken", shows(plot, crank, "Broken"))
	command(a, "RepairAll")
	check("and runs once mended", shows(plot, crank, "Running"))

	-- Coming back later
	command(a, "SwitchMachine", plot, pump)
	check("the pump is off", shows(plot, pump, "Off"))
	SessionService.save(a)
	local saved = dataOf(a).bunkers[1]
	check("stores are saved", saved.systems.fuel > 0 and saved.systems.water > 0)
	check("and so is the switch", saved.systems.off ~= "", saved.systems.off)
	local before = PlotService.countStructures(plot)
	local fuel = saved.systems.fuel
	PlotService.release(a)
	check("the bunker is gone", PlotService.getPlotId(a) == nil)
	check("and comes back", PlotService.assign(a, saved))
	plot = PlotService.getPlotId(a) :: number
	contents = PlotService.getContents(plot) :: Folder
	check("with everything in it", PlotService.countStructures(plot) == before)
	local back = assert(PlotService.getSystems(plot))
	check("and its fuel", math.abs(back.fuel - fuel) < 1, back.fuel)
	local offPump = 0
	for _, placement in PlotService.getPlacements(plot) do
		if placement.structureId == "SumpPump" then
			offPump = placement.id
		end
	end
	check("and the pump still off", shows(plot, offPump, "Off"))
	check("the achievement for running machines came", dataOf(a).achievements.Machines1 == true)

	check("c played on", c.Parent ~= nil)
end

Harness.run("Phase5", run)
