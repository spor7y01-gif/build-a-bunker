--!strict
-- Power, stores, air and temperature: what runs, why the rest does not, and what players can do about it.
-- The service around it needs Roblox, and is tested by tests/studio/Phase5.server.luau.
local BuildCost = require("../../src/shared/Util/BuildCost")
local BunkerLayout = require("../../src/shared/Util/BunkerLayout")
local BunkerSystems = require("../../src/shared/Util/BunkerSystems")
local DisasterRules = require("../../src/shared/Util/DisasterRules")
local EconomyConfig = require("../../src/shared/Config/EconomyConfig")
local GameConfig = require("../../src/shared/Config/GameConfig")
local Grid = require("../../src/shared/Util/Grid")
local LifeSupport = require("../../src/shared/Util/LifeSupport")
local LifeSupportConfig = require("../../src/shared/Config/LifeSupportConfig")
local MachineStatusCatalog = require("../../src/shared/Config/MachineStatusCatalog")
local MachineTierCatalog = require("../../src/shared/Config/MachineTierCatalog")
local MaterialCatalog = require("../../src/shared/Config/MaterialCatalog")
local RemoteDefinitions = require("../../src/shared/Net/RemoteDefinitions")
local StructureCatalog = require("../../src/shared/Config/StructureCatalog")
local Tiers = require("../../src/shared/Util/Tiers")
local WorldConfig = require("../../src/shared/Config/WorldConfig")

local size = GameConfig.plotCells
local FLOOR = 10

-- An empty hall on one layer, reached by a shaft, where machines can be put anywhere.
local function hall(width: number, depth: number)
	local open: { [number]: boolean } = {}
	for x = 0, width - 1 do
		for z = 0, depth - 1 do
			open[Grid.toIndex(size, x, FLOOR, z)] = true
		end
	end
	-- Down from the entrance, and along to the hall.
	local entrance = WorldConfig.starterOpenCells[1]
	for y = entrance.y, FLOOR do
		open[Grid.toIndex(size, entrance.x, y, entrance.z)] = true
	end
	for x = math.min(entrance.x, width - 1), entrance.x do
		open[Grid.toIndex(size, x, FLOOR, entrance.z)] = true
	end
	for z = 0, entrance.z do
		open[Grid.toIndex(size, math.min(entrance.x, width - 1), FLOOR, z)] = true
	end
	local layout = BunkerLayout.new(function(index: number): boolean
		return open[index] == true
	end)
	local conditionOf: { [number]: number } = {}
	local state = LifeSupport.load({ water = 10, food = 10 })
	local conditions = BunkerSystems.FINE
	local around: LifeSupport.Surroundings =
		{ people = 0, chill = 0, airShare = 1, floodedLayer = nil }

	local function report(): BunkerSystems.Report
		return BunkerSystems.report({
			isOpen = function(index: number): boolean
				return open[index] == true
			end,
			placements = layout.all(),
			works = function(id: number): boolean
				return (conditionOf[id] or 1) >= 0.35
			end,
			isDoorOpen = function(): boolean
				return false
			end,
			condition = function(id: number): number
				return conditionOf[id] or 1
			end,
			isOff = function(id: number): boolean
				return state.off[id] == true
			end,
			conditions = conditions,
		})
	end
	return {
		layout = layout,
		state = state,
		around = around,
		condition = conditionOf,
		report = report,
		put = function(id: string, x: number, z: number, tier: number?): number
			local placement = {
				id = layout.nextId(),
				structureId = id,
				x = x,
				y = FLOOR,
				z = z,
				rotation = 0,
				tier = tier or 1,
				paint = 0,
			}
			-- What hangs on a wall needs one, which does not matter here.
			layout.add(placement)
			return placement.id
		end,
		conditions = function(): BunkerSystems.Conditions
			return conditions
		end,
		-- Lets time pass a second at a time, as on the server.
		run = function(seconds: number)
			for _ = 1, seconds do
				conditions = LifeSupport.step(state, report(), around, conditions, 1)
			end
		end,
	}
end

local function close(a: number, b: number): boolean
	return math.abs(a - b) < 1e-3
end

return {
	["every status says what to do, and only running ones run"] = function()
		for _, status in MachineStatusCatalog.list do
			assert(#status.label > 0 and #status.label <= 14, status.id)
			assert(#status.advice > 0, status.id)
			assert(string.match(status.colorHex, "^#%x%x%x%x%x%x$"), status.id)
			assert(not (status.runs and status.level == "Fault"), status.id)
		end
	end,

	["machines are complete"] = function()
		local materials: { [string]: MaterialCatalog.Material } = {}
		for _, material in MaterialCatalog do
			materials[material.id] = material
		end
		for _, structure in StructureCatalog do
			assert(not (structure.hasMarks and structure.hasTiers), structure.id)
			if structure.fuelPerMinute then
				assert(structure.fuelStorage, `{structure.id} has nowhere to keep fuel`)
				assert(structure.power > 0, structure.id)
			end
			if structure.hasMarks then
				-- Every mark is better and costs something.
				for tier = 2, #MachineTierCatalog do
					assert(Tiers.output(structure, tier) > Tiers.output(structure, tier - 1))
					assert(
						Tiers.durability(structure, tier) > Tiers.durability(structure, tier - 1)
					)
					local cost = BuildCost.upgrade(structure, tier - 1) :: BuildCost.Cost
					assert(cost.cash > 0, structure.id)
				end
				assert(BuildCost.upgrade(structure, #MachineTierCatalog) == nil)
			end
		end
		for _, supply in LifeSupportConfig.supplies do
			for id in supply.takes do
				assert(materials[id], `{supply.id} uses unknown material {id}`)
			end
		end
	end,

	["a machine too far from power is not connected, and a Junction Box connects it"] = function()
		local bunker = hall(16, 5)
		bunker.put("HandCrankGenerator", 0, 0)
		local fan = bunker.put("VentFan", 9, 0)
		assert(bunker.report().status[fan] == "Disconnected")
		local box = bunker.put("JunctionBox", 5, 1)
		local report = bunker.report()
		assert(report.status[fan] == "Running" and report.running[fan])
		assert(report.status[box] == "Running" and report.faults == 0)
		-- A broken box passes nothing on.
		bunker.condition[box] = 0.1
		report = bunker.report()
		assert(report.status[fan] == "Disconnected" and report.status[box] == "Broken")
		assert(report.faults == 2)
	end,

	["a Junction Box that reaches nothing says so, and so does what is near it"] = function()
		local bunker = hall(16, 5)
		local box = bunker.put("JunctionBox", 13, 1)
		local fan = bunker.put("VentFan", 12, 0)
		-- With no power anywhere, a longer line would not help.
		assert(bunker.report().status[fan] == "NoPower")
		bunker.put("HandCrankGenerator", 0, 0)
		local report = bunker.report()
		assert(report.status[fan] == "Disconnected" and report.status[box] == "Disconnected")
		assert(report.powerWanted == 0, "more power would not reach the fan")
		bunker.put("JunctionBox", 4, 1)
		bunker.put("JunctionBox", 9, 1)
		report = bunker.report()
		assert(report.running[fan] and report.running[box] and report.faults == 0)
	end,

	["too little power stops the newest machines, and switching off helps"] = function()
		local bunker = hall(4, 4)
		local first = bunker.put("VentFan", 0, 0)
		assert(bunker.report().status[first] == "NoPower")
		bunker.put("HandCrankGenerator", 1, 0)
		local second = bunker.put("SpaceHeater", 2, 0)
		local third = bunker.put("SumpPump", 3, 0)
		local report = bunker.report()
		assert(report.running[first] and report.running[second])
		assert(report.status[third] == "Overloaded")
		assert(report.powerMade == 4 and report.powerUsed == 4 and report.powerWanted == 5)
		bunker.state.off[second] = true
		report = bunker.report()
		assert(report.status[second] == "Off" and report.running[third])
		assert(report.faults == 0, "a machine that is off is not a fault")
		-- So does a better generator.
		bunker.state.off[second] = nil
		bunker.put("HandCrankGenerator", 1, 1, 2)
		assert(bunker.report().running[third])
	end,

	["a battery carries a bunker through, then runs dry and stays off until refilled"] = function()
		local bunker = hall(6, 4)
		local crank = bunker.put("HandCrankGenerator", 0, 0)
		local battery = bunker.put("BatteryBank", 1, 0)
		local storage = bunker.report().chargeStorage
		assert(storage == 24)
		bunker.run(60)
		assert(close(bunker.state.charge, 4), `{bunker.state.charge}`)
		-- Three more than the crank can feed, so 2 a minute come out of the battery.
		local fans = { bunker.put("VentFan", 2, 0), bunker.put("VentFan", 3, 0) }
		local last = bunker.put("SpaceHeater", 4, 0)
		assert(bunker.report().running[last] and bunker.report().chargeFlow == -2)
		bunker.run(110)
		assert(bunker.report().running[last], "stopped with charge left")
		bunker.run(20)
		local report = bunker.report()
		assert(report.status[battery] == "Empty" and report.status[last] == "Overloaded")
		assert(report.running[fans[1]] and report.running[fans[2]])
		-- It must not flicker: with nothing to spare it stays off.
		bunker.run(120)
		assert(bunker.report().status[last] == "Overloaded" and bunker.state.charge == 0)
		bunker.state.off[fans[1]] = true
		bunker.run(60 * 2)
		-- Now the heater fits without the battery.
		assert(bunker.report().running[last])
		bunker.condition[crank] = 0
		assert(bunker.report().status[last] == "NoPower")
	end,

	["a burner needs fuel, and burns less when little is asked of it"] = function()
		local bunker = hall(4, 4)
		local burner = bunker.put("ScrapBurner", 0, 0)
		bunker.run(1)
		assert(bunker.report().status[burner] == "NoFuel" and bunker.report().powerMade == 0)
		bunker.state.fuel = 10
		bunker.run(1)
		assert(bunker.report().powerMade == 10)
		local before = bunker.state.fuel
		bunker.run(60)
		local idle = before - bunker.state.fuel
		assert(close(idle, LifeSupportConfig.idleFuelShare), `{idle}`)
		for x = 1, 3 do
			bunker.put("SpaceHeater", x, 0)
			bunker.put("SpaceHeater", x, 1)
		end
		before = bunker.state.fuel
		bunker.run(60)
		assert(close(before - bunker.state.fuel, 1), "a full load burns the most")
	end,

	["water runs from purifier to farm to locker, and stops with the purifier"] = function()
		local bunker = hall(8, 4)
		bunker.put("ScrapBurner", 0, 0)
		bunker.state.fuel = 20
		local purifier = bunker.put("WaterPurifier", 1, 0)
		local farm = bunker.put("MushroomFarm", 3, 0)
		bunker.run(60)
		assert(close(bunker.state.water, 12) and close(bunker.state.food, 14))
		bunker.state.off[purifier] = true
		bunker.run(60 * 7)
		assert(bunker.state.water == 0 and bunker.report().status[farm] == "NoWater")
		bunker.state.off[purifier] = nil
		bunker.run(60 * 2)
		assert(bunker.report().running[farm], "never recovered")
		-- Nothing goes over what fits.
		bunker.run(60 * 10)
		assert(bunker.state.food == LifeSupportConfig.baseFood)
		bunker.put("FoodLocker", 5, 0)
		bunker.run(60 * 5)
		assert(bunker.state.food > LifeSupportConfig.baseFood)
	end,

	["a small bunker breathes by itself, and a large one needs fans"] = function()
		local small = hall(5, 5)
		small.around.people = 3
		small.run(120)
		assert(small.state.air == 100)
		local large = hall(16, 16)
		large.run(300)
		assert(large.state.air < LifeSupportConfig.stuffyBelow, `{large.state.air}`)
		large.put("HandCrankGenerator", 0, 0)
		large.put("HandCrankGenerator", 1, 0)
		for x = 2, 4 do
			large.put("VentFan", x, 0)
		end
		large.run(120)
		assert(large.state.air == 100, `{large.state.air}`)
	end,

	["big machines need cooling, and an overheated bunker recovers"] = function()
		local bunker = hall(8, 8)
		bunker.state.fuel = 20
		bunker.put("GeothermalPlant", 0, 0)
		bunker.put("ScrapBurner", 3, 0)
		local purifier = bunker.put("WaterPurifier", 4, 0)
		bunker.run(120)
		local report = bunker.report()
		assert(report.status[purifier] == "Overheated" and report.powerMade > 0)
		assert(not LifeSupport.isComfortable(bunker.state))
		bunker.put("AirChiller", 0, 3)
		bunker.put("AirChiller", 1, 3)
		-- The burner uses up air too.
		bunker.put("VentFan", 2, 3)
		bunker.run(120)
		assert(bunker.report().running[purifier], `{bunker.state.temperature} degrees`)
		assert(LifeSupport.isComfortable(bunker.state))
	end,

	["a blizzard freezes pipes unless a heater runs, and a heater never overheats"] = function()
		local chill = (assert(DisasterRules.get("Blizzard"))).tuning.bunkerChill
		local bunker = hall(6, 4)
		bunker.put("HandCrankGenerator", 0, 0, 3)
		local purifier = bunker.put("WaterPurifier", 1, 0)
		bunker.around.chill = chill
		bunker.run(90)
		assert(bunker.report().status[purifier] == "Frozen", `{bunker.state.temperature}`)
		bunker.put("SpaceHeater", 3, 0)
		bunker.run(60)
		assert(bunker.report().running[purifier], `{bunker.state.temperature}`)
		bunker.around.chill = 0
		bunker.run(120)
		assert(bunker.state.temperature == LifeSupportConfig.comfortTemperature)
	end,

	["water stops what stands in it, but not pumps"] = function()
		local bunker = hall(6, 4)
		local crank = bunker.put("HandCrankGenerator", 0, 0)
		local pump = bunker.put("SumpPump", 1, 0)
		bunker.around.floodedLayer = FLOOR
		bunker.run(1)
		local report = bunker.report()
		assert(report.status[crank] == "Flooded" and report.status[pump] == "NoPower")
		bunker.around.floodedLayer = FLOOR + 1
		bunker.run(1)
		assert(bunker.report().running[pump])

		local cellStuds = GameConfig.cellSizeStuds
		local deep = LifeSupportConfig.floodedDepthStuds / cellStuds
		assert(LifeSupport.floodedLayer(nil, cellStuds) == nil)
		-- The floor of layer 1 is 2 layers down.
		assert(LifeSupport.floodedLayer(2 - deep - 0.01, cellStuds) == 1)
		assert(LifeSupport.floodedLayer(2 - deep + 0.01, cellStuds) == 2)
	end,

	["lightning cuts the power for a while"] = function()
		local bunker = hall(4, 4)
		bunker.put("HandCrankGenerator", 0, 0)
		local fan = bunker.put("VentFan", 1, 0)
		bunker.state.trippedSeconds = 5
		bunker.run(1)
		assert(bunker.report().status[fan] == "Tripped")
		bunker.run(5)
		assert(bunker.report().running[fan])
	end,

	["worn machines give less but keep going"] = function()
		local bunker = hall(4, 4)
		local crank = bunker.put("HandCrankGenerator", 0, 0)
		bunker.condition[crank] = LifeSupportConfig.wornBelow - 0.05
		local report = bunker.report()
		assert(report.status[crank] == "Worn" and report.running[crank])
		assert(close(report.powerMade, 4 * LifeSupportConfig.wornOutput))
		assert(LifeSupportConfig.wearDownTo > 0.35, "running a machine would break it")
	end,

	["wide ceilings make a bunker weak"] = function()
		assert(hall(3, 3).report().integrity == 1)
		local weak = hall(12, 12).report().integrity
		assert(weak < 0.5)
		assert(LifeSupport.damageFactor(1) == 1)
		assert(LifeSupport.damageFactor(0) == LifeSupportConfig.weakDamageFactor)
	end,

	["comfort is a small bonus and never a need"] = function()
		local state = LifeSupport.load({ water = 5, food = 5 })
		assert(LifeSupport.xpFactor(state) > 1 and LifeSupport.xpFactor(state) <= 1.2)
		assert(LifeSupport.xpFactor(LifeSupport.load(nil)) == 1)
	end,

	["stores and switches survive being saved, by position"] = function()
		local state = LifeSupport.load(nil)
		state.charge, state.fuel, state.water, state.food = 3.456, 2, 7, 1
		state.off = { [4] = true, [12] = true }
		local saved = LifeSupport.save(state, { 4, 9, 12 })
		assert(saved.off == "1,3" and saved.charge == 3.5)
		local again = LifeSupport.load(saved)
		assert(again.off[1] and again.off[3] and not again.off[2] and again.water == 7)
		-- Nonsense in a save counts as empty, and never as a number that spreads.
		local bad = LifeSupport.load({ charge = 0 / 0, fuel = -5, water = "x", off = 3 })
		assert(bad.charge == 0 and bad.fuel == 0 and bad.water == 0 and next(bad.off) == nil)
	end,

	["machine upgrades can be saved, and furniture still has none"] = function()
		local layout = hall(4, 4)
		layout.put("HandCrankGenerator", 0, 0, 3)
		assert(BunkerLayout.read(layout.layout.encode()))
		layout.put("Stool", 1, 0, 2)
		assert(not BunkerLayout.read(layout.layout.encode()))
	end,

	["supplies are checked before anything uses them"] = function()
		local validate = RemoteDefinitions.AddSupply.validate
		assert(validate("Fuel", 1, 2) and validate("Fuel", LifeSupportConfig.mostHelpings, 2))
		assert(not validate("Fuel", 0, 2) and not validate("Fuel", 1.5, 2))
		assert(not validate("Fuel", 0 / 0, 2) and not validate("Fuel", 1) and not validate(1, 1, 1))
		assert(not validate("Fuel", LifeSupportConfig.mostHelpings + 1, 2))
		assert(LifeSupportConfig.mostHelpings <= EconomyConfig.maxTradeCount)
	end,

	["a report on a full bunker is quick"] = function()
		local bunker = hall(16, 16)
		for x = 0, 15 do
			for z = 0, 15 do
				bunker.put(if (x + z) % 4 == 0 then "HandCrankGenerator" else "VentFan", x, z)
			end
		end
		local started = os.clock()
		for _ = 1, 10 do
			bunker.report()
		end
		local each = (os.clock() - started) / 10
		assert(each < 0.05, `{each * 1000} ms`)
	end,
}
