--!strict
-- What one bunker can do right now, worked out from its cells and structures: which machines run and why
-- the others do not, what they make and use, and what the bunker can stand up to. Disasters ask only this
-- report, never the structures themselves. LifeSupport uses it to fill and empty the stores over time,
-- and hands back the Conditions that the next report depends on.

local DisasterConfig = require("../Config/DisasterConfig")
local GameConfig = require("../Config/GameConfig")
local LifeSupportConfig = require("../Config/LifeSupportConfig")
local MachineStatusCatalog = require("../Config/MachineStatusCatalog")
local StructureCatalog = require("../Config/StructureCatalog")
local WorldConfig = require("../Config/WorldConfig")
local BunkerLayout = require("./BunkerLayout")
local Grid = require("./Grid")
local Tiers = require("./Tiers")

type Placement = BunkerLayout.Placement

-- What the state of the stores and the surroundings do to machines.
export type Conditions = {
	charged: boolean, -- The batteries have something in them.
	fueled: boolean,
	watered: boolean,
	frozen: boolean,
	hot: boolean,
	overheated: boolean,
	tripped: boolean, -- Lightning cut the power.
	floodedLayer: number?, -- Machines on the floor of this layer, and everything below, are under water.
}

export type Source = {
	isOpen: (index: number) -> boolean,
	placements: { Placement },
	-- Whether a structure is in good enough repair to do its job.
	works: (id: number) -> boolean,
	isDoorOpen: (id: number) -> boolean,
	-- From 0 to 1. Without it everything is as good as new.
	condition: ((id: number) -> number)?,
	isOff: ((id: number) -> boolean)?,
	conditions: Conditions?,
}

export type Report = {
	openCells: number,
	openPerLayer: { [number]: number }, -- Layers without a dug cell are left out.
	deepestLayer: number,
	-- Behind closed doors and walls, seen from the entrance. Everything else lets the weather in.
	isSealed: (x: number, y: number, z: number) -> boolean,
	sealedCells: number,
	machines: { number }, -- Placement ids of everything that makes, stores or uses power.
	running: { [number]: boolean }, -- Machines that work and have what they need.
	-- For everything with a job to do, an id from MachineStatusCatalog.
	status: { [number]: string },
	faults: number, -- How many of those need the player.

	-- Power is a level. Everything else that is made or used is per minute.
	powerMade: number,
	powerUsed: number, -- By the machines that run.
	powerWanted: number, -- By everything that is switched on and could run.
	chargeStorage: number,
	chargeFlow: number, -- What the batteries gain, or lose when below zero.
	fuelStorage: number,
	fuelUsed: number, -- For the power that is needed now.
	fuelUsedCharging: number, -- While there are batteries to fill.
	waterStorage: number,
	waterMade: number,
	waterUsed: number,
	foodStorage: number,
	foodMade: number,
	airMade: number, -- By machines.
	airUsed: number, -- By machines.
	wasteHeat: number,
	cooling: number,
	warmth: number, -- The heat of all running heaters together.
	integrity: number, -- From 0 to 1. Falls with wide ceilings and broken pieces.

	broken: number, -- Structures too damaged to work.
	drainage: number,
	surgeProtection: number,
	heaters: number, -- Running ones.
	heatAt: (x: number, y: number, z: number) -> number,
	-- The material tier of the working ceiling panel over a cell, or 0 for bare rock.
	ceilingTier: (x: number, y: number, z: number) -> number,
	-- How much of the dug space in the first layers has a ceiling, from 0 to 1. Stairs do not count.
	ceilingShare: (layers: number) -> number,
	-- Whether rock overhead has a wall, pillar or door close enough to rest on.
	isSupported: (x: number, y: number, z: number) -> boolean,
	-- Cells whose rock ceiling spans too far. Worked out when first asked for.
	looseCells: () -> { number },
}

local size = GameConfig.plotCells
local SUPPORT_REACH = GameConfig.maxUnsupportedSpan / 2
local ENTRANCE = WorldConfig.starterOpenCells[1]

local byId: { [string]: StructureCatalog.Structure } = {}
for _, structure in StructureCatalog do
	byId[structure.id] = structure
end

-- The starter room's own ceiling, which PlotBuilder makes.
local builtInCeiling: { [number]: boolean } = {}
for _, entry in WorldConfig.builtInSlots do
	if entry.slot == "Ceiling" then
		builtInCeiling[Grid.toIndex(size, entry.x, entry.y, entry.z)] = true
	end
end

local noBuild: { [number]: boolean } = {}
for _, cell in WorldConfig.noBuildCells do
	noBuild[Grid.toIndex(size, cell.x, cell.y, cell.z)] = true
end

local FINE: Conditions = {
	charged = true,
	fueled = true,
	watered = true,
	frozen = false,
	hot = false,
	overheated = false,
	tripped = false,
	floodedLayer = nil,
}

local function conditionOf(source: Source, id: number): number
	return if source.condition then source.condition(id) else 1
end

local function usesPower(structure: StructureCatalog.Structure): boolean
	return structure.power ~= 0 or structure.chargeStorage ~= nil
end

local BunkerSystems = {}

-- Shared by every bunker, so never change it.
BunkerSystems.FINE = FINE

-- Whether players should be told how it is doing. A lamp or a table has nothing to tell.
function BunkerSystems.isMachine(structure: StructureCatalog.Structure): boolean
	return structure.hasMarks == true or structure.carriesPower == true or usesPower(structure)
end

function BunkerSystems.canSwitch(structure: StructureCatalog.Structure): boolean
	return structure.power ~= 0
end

-- Generators, batteries and Junction Boxes, which pass power on to what is near.
function BunkerSystems.carriesPower(structure: StructureCatalog.Structure): boolean
	return structure.carriesPower == true or structure.power > 0 or structure.chargeStorage ~= nil
end

local function inReach(a: Placement, b: Placement): boolean
	local reach = LifeSupportConfig.powerReachCells
	return math.abs(a.x - b.x) <= reach
		and math.abs(a.z - b.z) <= reach
		and math.abs(a.y - b.y) <= LifeSupportConfig.powerReachLayers
end

-- Whether something at this cell could get power, for the preview while building.
function BunkerSystems.isNearPower(
	placements: { Placement },
	x: number,
	y: number,
	z: number
): boolean
	for _, placement in placements do
		if
			BunkerSystems.carriesPower(byId[placement.structureId])
			and math.abs(placement.x - x) <= LifeSupportConfig.powerReachCells
			and math.abs(placement.z - z) <= LifeSupportConfig.powerReachCells
			and math.abs(placement.y - y) <= LifeSupportConfig.powerReachLayers
		then
			return true
		end
	end
	return false
end

type Network = {
	made: number,
	wanted: number,
	used: number,
	fuel: number,
	hasBattery: boolean,
}

type Plant = {
	machines: { number },
	status: { [number]: string },
	running: { [number]: boolean },
	made: number,
	wanted: number,
	used: number,
	chargeFlow: number,
	fuelUsed: number,
	fuelUsedCharging: number,
}

-- Decides what every machine is doing. What carries power and is in reach of each other forms a network,
-- without any wires. Each network runs its machines in the order they were built until its power is used
-- up, so the newest stop first. All batteries share one charge.
local function powerPlant(source: Source): Plant
	local conditions = source.conditions or FINE
	local isOff = source.isOff
	local machines: { number } = {}
	local status: { [number]: string } = {}
	local nodes: { Placement } = {}
	local networkOf: { [Placement]: Network } = {}
	local users: { Placement } = {}

	-- Everything that stops a machine apart from missing power.
	local function trouble(placement: Placement, structure: StructureCatalog.Structure): string?
		if not source.works(placement.id) then
			return "Broken"
		end
		local flooded = conditions.floodedLayer
		if flooded and not structure.waterproof then
			-- What hangs on a wall or ceiling stays dry until the layer is full.
			local onFloor = structure.slot == "Body" or structure.slot == "Floor"
			if placement.y > flooded or (onFloor and placement.y == flooded) then
				return "Flooded"
			end
		end
		if BunkerSystems.canSwitch(structure) and isOff and isOff(placement.id) then
			return "Off"
		end
		if conditions.tripped and usesPower(structure) then
			return "Tripped"
		end
		if conditions.frozen and structure.freezes then
			return "Frozen"
		end
		-- Generators only get weaker. If they stopped, nothing could cool the bunker down again.
		if conditions.overheated and structure.power < 0 and structure.wasteHeat then
			return "Overheated"
		end
		if structure.fuelPerMinute and not conditions.fueled then
			return "NoFuel"
		end
		if structure.water < 0 and not conditions.watered then
			return "NoWater"
		end
		return nil
	end

	for _, placement in source.placements do
		local structure = byId[placement.structureId]
		if not BunkerSystems.isMachine(structure) then
			continue
		end
		if usesPower(structure) then
			table.insert(machines, placement.id)
		end
		local problem = trouble(placement, structure)
		local carries = BunkerSystems.carriesPower(structure)
		if carries and problem ~= "Broken" and problem ~= "Flooded" then
			table.insert(nodes, placement)
		end
		if problem then
			status[placement.id] = problem
		elseif structure.power < 0 then
			table.insert(users, placement)
		elseif structure.chargeStorage and not conditions.charged then
			status[placement.id] = "Empty"
		else
			status[placement.id] = "Running"
		end
	end

	local networks: { Network } = {}
	for _, first in nodes do
		if networkOf[first] then
			continue
		end
		local network: Network = { made = 0, wanted = 0, used = 0, fuel = 0, hasBattery = false }
		table.insert(networks, network)
		networkOf[first] = network
		local queue = { first }
		local at = 1
		while queue[at] do
			local placement = queue[at]
			at += 1
			local structure = byId[placement.structureId]
			local state = status[placement.id]
			if structure.power > 0 and state == "Running" then
				local output = Tiers.output(structure, placement.tier)
				if conditionOf(source, placement.id) < LifeSupportConfig.wornBelow then
					output *= LifeSupportConfig.wornOutput
				end
				if conditions.hot then
					output *= LifeSupportConfig.hotGeneratorOutput
				end
				network.made += structure.power * output
				network.fuel += structure.fuelPerMinute or 0
			end
			if structure.chargeStorage and (state == "Running" or state == "Empty") then
				network.hasBattery = true
			end
			for _, other in nodes do
				if not networkOf[other] and inReach(placement, other) then
					networkOf[other] = network
					table.insert(queue, other)
				end
			end
		end
	end

	-- Whether there is power at all decides what a machine without it should tell the player.
	local anyPower = false
	for _, network in networks do
		anyPower = anyPower or network.made > 0 or (network.hasBattery and conditions.charged)
	end
	local without = if anyPower then "Disconnected" else "NoPower"
	for _, placement in nodes do
		local network = networkOf[placement]
		local structure = byId[placement.structureId]
		if structure.carriesPower and anyPower and network.made == 0 and not network.hasBattery then
			status[placement.id] = "Disconnected"
		end
	end

	for _, placement in users do
		local need = -byId[placement.structureId].power
		-- Within reach of two networks, it uses the one with more to spare.
		local best: Network? = nil
		for _, node in nodes do
			if inReach(placement, node) then
				local network = networkOf[node]
				if not best or network.made - network.used > best.made - best.used then
					best = network
				end
			end
		end
		if not best then
			status[placement.id] = without
			continue
		end
		-- More power would not reach a machine that is cut off, so it does not count as wanted.
		if best.made > 0 or best.hasBattery or not anyPower then
			best.wanted += need
		end
		local onBattery = best.hasBattery and conditions.charged
		-- The small margin is for sums like 0.7 + 0.1.
		if onBattery or best.used + need <= best.made + 1e-6 then
			best.used += need
			status[placement.id] = "Running"
		else
			status[placement.id] = if best.made > 0 then "Overloaded" else without
		end
	end

	local plant: Plant = {
		machines = machines,
		status = status,
		running = {},
		made = 0,
		wanted = 0,
		used = 0,
		chargeFlow = 0,
		fuelUsed = 0,
		fuelUsedCharging = 0,
	}
	for _, network in networks do
		plant.made += network.made
		plant.wanted += network.wanted
		plant.used += network.used
		if network.hasBattery then
			plant.chargeFlow += network.made - network.used
		end
		if network.made > 0 then
			local load = math.clamp(network.used / network.made, LifeSupportConfig.idleFuelShare, 1)
			plant.fuelUsed += network.fuel * load
			plant.fuelUsedCharging += network.fuel * (if network.hasBattery then 1 else load)
		end
	end
	for _, placement in source.placements do
		local structure = byId[placement.structureId]
		if status[placement.id] ~= "Running" then
			continue
		end
		plant.running[placement.id] = true
		if conditionOf(source, placement.id) < LifeSupportConfig.wornBelow then
			status[placement.id] = "Worn"
		elseif conditions.hot and structure.power > 0 then
			status[placement.id] = "Hot"
		end
	end
	return plant
end

function BunkerSystems.report(source: Source): Report
	local openCells: { number } = {}
	local openPerLayer: { [number]: number } = {}
	local deepest = 0
	for index = 0, Grid.count(size) - 1 do
		if source.isOpen(index) then
			table.insert(openCells, index)
			local layer = index // (size.x * size.z)
			openPerLayer[layer] = (openPerLayer[layer] or 0) + 1
			deepest = layer
		end
	end

	local function open(x: number, y: number, z: number): boolean
		return Grid.contains(size, x, y, z) and source.isOpen(Grid.toIndex(size, x, y, z))
	end

	-- What the structures do.
	local shutCells: { [number]: boolean } = {} -- Closed doors.
	local supports: { [number]: boolean } = {}
	local ceilings: { [number]: number } = {}
	local floors: { [number]: boolean } = {}
	local walls: { [number]: boolean } = {} -- Cell times 4, plus side.
	local broken, brokenPieces = 0, 0
	local plant = powerPlant(source)
	local running, status = plant.running, plant.status
	local heaters: { { x: number, y: number, z: number, heat: number } } = {}
	local totals = {
		drainage = 0,
		surgeProtection = 0,
		chargeStorage = 0,
		fuelStorage = 0,
		waterStorage = LifeSupportConfig.baseWater,
		waterMade = 0,
		waterUsed = 0,
		foodStorage = LifeSupportConfig.baseFood,
		foodMade = 0,
		airMade = 0,
		airUsed = 0,
		wasteHeat = 0,
		cooling = 0,
		warmth = 0,
	}

	for _, placement in source.placements do
		local structure = byId[placement.structureId]
		local works = source.works(placement.id)
		local grade = Tiers.output(structure, placement.tier)
		if not works then
			broken += 1
			brokenPieces += if structure.category == "Structure" then 1 else 0
			continue
		end
		-- What is stored stays stored while a machine is off.
		totals.chargeStorage += (structure.chargeStorage or 0) * grade
		totals.fuelStorage += (structure.fuelStorage or 0) * grade
		totals.waterStorage += (structure.waterStorage or 0) * grade
		totals.foodStorage += (structure.foodStorage or 0) * grade
		if status[placement.id] and not running[placement.id] then
			continue
		end
		local worn = conditionOf(source, placement.id) < LifeSupportConfig.wornBelow
		local output = grade * (if worn then LifeSupportConfig.wornOutput else 1)
		totals.waterMade += math.max(0, structure.water) * output
		totals.waterUsed += math.max(0, -structure.water)
		totals.foodMade += math.max(0, structure.food) * output
		totals.airMade += math.max(0, structure.air) * output
		totals.airUsed += math.max(0, -structure.air)
		totals.wasteHeat += structure.wasteHeat or 0
		totals.cooling += (structure.cooling or 0) * output
		totals.drainage += (structure.drainage or 0) * output
		totals.surgeProtection += math.floor((structure.surgeProtection or 0) * grade)
		if structure.heat then
			totals.warmth += structure.heat * output
			table.insert(heaters, {
				x = placement.x,
				y = placement.y,
				z = placement.z,
				heat = structure.heat * output,
			})
		end

		local width, height, depth = BunkerLayout.footprint(structure, placement.rotation)
		for x = placement.x, placement.x + width - 1 do
			for y = placement.y, placement.y + height - 1 do
				for z = placement.z, placement.z + depth - 1 do
					local index = Grid.toIndex(size, x, y, z)
					if structure.supportsCeiling then
						supports[index] = true
					end
					if structure.slot == "Ceiling" then
						ceilings[index] = placement.tier
					end
					if not structure.seals then
						continue
					end
					if structure.slot == "Floor" then
						floors[index] = true
					elseif structure.slot == "Wall" then
						walls[index * 4 + placement.rotation] = true
					elseif structure.slot == "Body" and not source.isDoorOpen(placement.id) then
						shutCells[index] = true
					end
				end
			end
		end
	end

	-- Spreads from the entrance to every cell the weather can reach.
	local exposed: { [number]: boolean } = {}
	local exposedCount = 0
	local queue = { Grid.toIndex(size, ENTRANCE.x, ENTRANCE.y, ENTRANCE.z) }
	exposed[queue[1]] = true
	local at = 1
	while queue[at] do
		local index = queue[at]
		at += 1
		exposedCount += 1
		local x, y, z = Grid.fromIndex(size, index)
		local function enter(nx: number, ny: number, nz: number, blocked: boolean)
			if blocked or not open(nx, ny, nz) then
				return
			end
			local nextIndex = Grid.toIndex(size, nx, ny, nz)
			if not exposed[nextIndex] and not shutCells[nextIndex] then
				exposed[nextIndex] = true
				table.insert(queue, nextIndex)
			end
		end
		for side = 0, 3 do
			local dx, dz = BunkerLayout.back(side)
			local nx, nz = x + dx, z + dz
			local blocked = walls[index * 4 + side] == true
			if not blocked and Grid.contains(size, nx, y, nz) then
				blocked = walls[Grid.toIndex(size, nx, y, nz) * 4 + (side + 2) % 4] == true
			end
			enter(nx, y, nz, blocked)
		end
		if y > 0 then
			local above = Grid.toIndex(size, x, y - 1, z)
			enter(x, y - 1, z, ceilings[index] ~= nil or floors[above] == true)
		end
		if y < size.y - 1 then
			local below = Grid.toIndex(size, x, y + 1, z)
			enter(x, y + 1, z, floors[index] == true or ceilings[below] ~= nil)
		end
	end

	local function isSupported(x: number, y: number, z: number): boolean
		if open(x, y - 1, z) then
			return true -- No rock overhead to fall.
		end
		for nx = x - SUPPORT_REACH, x + SUPPORT_REACH do
			for nz = z - SUPPORT_REACH, z + SUPPORT_REACH do
				if not open(nx, y, nz) or supports[Grid.toIndex(size, nx, y, nz)] then
					return true
				end
			end
		end
		return false
	end

	local function ceilingTier(x: number, y: number, z: number): number
		local index = Grid.toIndex(size, x, y, z)
		return ceilings[index] or (if builtInCeiling[index] then 1 else 0)
	end

	local loose: { number }? = nil
	local function looseCells(): { number }
		if loose then
			return loose
		end
		local found: { number } = {}
		for _, index in openCells do
			if not isSupported(Grid.fromIndex(size, index)) then
				table.insert(found, index)
			end
		end
		loose = found
		return found
	end
	local weak = #looseCells() * LifeSupportConfig.looseCellWeight + brokenPieces

	local faults = 0
	for _, id in status do
		faults += if MachineStatusCatalog.byId[id].level == "Fault" then 1 else 0
	end

	return {
		openCells = #openCells,
		openPerLayer = openPerLayer,
		deepestLayer = deepest,
		isSealed = function(x: number, y: number, z: number): boolean
			return open(x, y, z) and not exposed[Grid.toIndex(size, x, y, z)]
		end,
		sealedCells = #openCells - exposedCount,
		machines = plant.machines,
		running = running,
		status = status,
		faults = faults,
		powerMade = plant.made,
		powerUsed = plant.used,
		powerWanted = plant.wanted,
		chargeStorage = totals.chargeStorage,
		chargeFlow = plant.chargeFlow,
		fuelStorage = totals.fuelStorage,
		fuelUsed = plant.fuelUsed,
		fuelUsedCharging = plant.fuelUsedCharging,
		waterStorage = totals.waterStorage,
		waterMade = totals.waterMade,
		waterUsed = totals.waterUsed,
		foodStorage = totals.foodStorage,
		foodMade = totals.foodMade,
		airMade = totals.airMade,
		airUsed = totals.airUsed,
		wasteHeat = totals.wasteHeat,
		cooling = totals.cooling,
		warmth = totals.warmth,
		integrity = if #openCells > 0 then math.clamp(1 - weak / #openCells, 0, 1) else 1,
		broken = broken,
		drainage = totals.drainage,
		surgeProtection = totals.surgeProtection,
		heaters = #heaters,
		heatAt = function(x: number, y: number, z: number): number
			local reach = DisasterConfig.heatReachCells
			local total, count = 0, 0
			for _, heater in heaters do
				local near = math.abs(heater.x - x) <= reach
					and math.abs(heater.z - z) <= reach
					and math.abs(heater.y - y) <= 1
				if near and count < DisasterConfig.mostHeaters then
					count += 1
					total += heater.heat
				end
			end
			return total
		end,
		ceilingTier = ceilingTier,
		ceilingShare = function(layers: number): number
			local counted, covered = 0, 0
			for _, index in openCells do
				local x, y, z = Grid.fromIndex(size, index)
				if y < layers and not noBuild[index] and not open(x, y - 1, z) then
					counted += 1
					covered += if ceilingTier(x, y, z) > 0 then 1 else 0
				end
			end
			return if counted > 0 then covered / counted else 1
		end,
		isSupported = isSupported,
		looseCells = looseCells,
	}
end

return BunkerSystems
