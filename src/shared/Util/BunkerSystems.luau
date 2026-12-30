--!strict
-- What one bunker can stand up to, worked out from its cells and structures. Disasters ask only this
-- report, never the structures themselves, so Phase 5 can replace the simple power sum below with
-- batteries, pipes and air without touching a disaster.

local DisasterConfig = require("../Config/DisasterConfig")
local GameConfig = require("../Config/GameConfig")
local StructureCatalog = require("../Config/StructureCatalog")
local WorldConfig = require("../Config/WorldConfig")
local BunkerLayout = require("./BunkerLayout")
local Grid = require("./Grid")

type Placement = BunkerLayout.Placement

export type Source = {
	isOpen: (index: number) -> boolean,
	placements: { Placement },
	-- Whether a structure is in good enough repair to do its job.
	works: (id: number) -> boolean,
	isDoorOpen: (id: number) -> boolean,
}

export type Report = {
	openCells: number,
	openPerLayer: { [number]: number }, -- Layers without a dug cell are left out.
	deepestLayer: number,
	-- Behind closed doors and walls, seen from the entrance. Everything else lets the weather in.
	isSealed: (x: number, y: number, z: number) -> boolean,
	sealedCells: number,
	machines: { number }, -- Placement ids of everything that makes or uses power.
	running: { [number]: boolean }, -- Machines that work and have the power they need.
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

local BunkerSystems = {}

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
	local machines: { number } = {}
	local running: { [number]: boolean } = {}
	local broken = 0
	local drainage, surgeProtection = 0, 0
	local heaters: { { x: number, y: number, z: number, heat: number } } = {}

	-- Generators first, then users in the order they were built until the power runs out.
	local spare = 0
	for _, placement in source.placements do
		local structure = byId[placement.structureId]
		if structure.power > 0 and source.works(placement.id) then
			spare += structure.power
			running[placement.id] = true
		end
	end
	for _, placement in source.placements do
		local structure = byId[placement.structureId]
		if structure.power ~= 0 then
			table.insert(machines, placement.id)
		end
		if not source.works(placement.id) then
			broken += 1
			continue
		end
		if structure.power < 0 then
			if spare + structure.power < 0 then
				continue
			end
			spare += structure.power
			running[placement.id] = true
		end
		drainage += structure.drainage or 0
		surgeProtection += structure.surgeProtection or 0
		if structure.heat then
			table.insert(heaters, {
				x = placement.x,
				y = placement.y,
				z = placement.z,
				heat = structure.heat :: number,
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

	return {
		openCells = #openCells,
		openPerLayer = openPerLayer,
		deepestLayer = deepest,
		isSealed = function(x: number, y: number, z: number): boolean
			return open(x, y, z) and not exposed[Grid.toIndex(size, x, y, z)]
		end,
		sealedCells = #openCells - exposedCount,
		machines = machines,
		running = running,
		broken = broken,
		drainage = drainage,
		surgeProtection = surgeProtection,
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
		looseCells = function(): { number }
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
		end,
	}
end

return BunkerSystems
