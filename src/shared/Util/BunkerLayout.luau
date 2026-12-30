--!strict
-- The structures in one bunker, and the rules for where they fit. It has no Roblox types. The server
-- keeps the real one, and a client keeps a copy to color its placement preview.

local BuildConfig = require("../Config/BuildConfig")
local BunkerTierCatalog = require("../Config/BunkerTierCatalog")
local GameConfig = require("../Config/GameConfig")
local StructureCatalog = require("../Config/StructureCatalog")
local WorldConfig = require("../Config/WorldConfig")
local Entitlements = require("./Entitlements")
local Grid = require("./Grid")
local LayoutCodec = require("./LayoutCodec")
local Tiers = require("./Tiers")

type Structure = StructureCatalog.Structure

-- A copy is handed out, so changing one does not change the bunker.
export type Placement = {
	id: number, -- Unique in this bunker until its owner leaves. Not saved.
	structureId: string,
	x: number,
	y: number,
	z: number,
	rotation: number,
	tier: number,
	paint: number,
}

export type BunkerLayout = {
	get: (id: number) -> Placement?,
	all: () -> { Placement },
	-- Why the structure cannot go there, or nil when it can. `movingId` is ignored as an obstacle.
	placeError: (
		structureId: string,
		x: number,
		y: number,
		z: number,
		rotation: number,
		movingId: number?
	) -> string?,
	-- Why the structure cannot be taken away, or nil when it can.
	removeError: (id: number) -> string?,
	-- Why digging out a solid cell would leave something hanging, or nil.
	digError: (x: number, y: number, z: number) -> string?,
	-- These trust the caller to have asked for the error first.
	add: (placement: Placement) -> (),
	remove: (id: number) -> (),
	restyle: (id: number, tier: number, paint: number) -> (),
	nextId: () -> number,
	hasWall: (x: number, y: number, z: number, side: number) -> boolean,
	-- Whether furniture, a machine or the entrance stairs fill the middle of a cell.
	hasBody: (x: number, y: number, z: number) -> boolean,
	encode: () -> string,
}

local size = GameConfig.plotCells
local IN_THE_WAY = "something is already there"

-- The direction a structure's back faces for each rotation, as x and z.
local BACK = { [0] = { 0, 1 }, [1] = { 1, 0 }, [2] = { 0, -1 }, [3] = { -1, 0 } }
local SLOT_NUMBER: { [string]: number } = { Floor = 0, Ceiling = 1, Body = 2, Wall = 4, Mount = 8 }
local SLOTS_PER_CELL = 12

local byId: { [string]: Structure } = {}
for _, structure in StructureCatalog do
	byId[structure.id] = structure
end

local function slotKey(x: number, y: number, z: number, slot: string, side: number): number
	local number = SLOT_NUMBER[slot]
	if slot == "Wall" or slot == "Mount" then
		number += side
	end
	return Grid.toIndex(size, x, y, z) * SLOTS_PER_CELL + number
end

local noBuild: { [number]: boolean } = {}
for _, cell in WorldConfig.noBuildCells do
	noBuild[Grid.toIndex(size, cell.x, cell.y, cell.z)] = true
end
local builtIn: { [number]: boolean } = {}
for _, entry in WorldConfig.builtInSlots do
	builtIn[slotKey(entry.x, entry.y, entry.z, entry.slot, entry.side)] = true
end

local BunkerLayout = {}

function BunkerLayout.structure(structureId: string): Structure?
	return byId[structureId]
end

-- What a locked structure needs, for messages and the catalog.
function BunkerLayout.lockText(structure: Structure): string
	local pass = if structure.collection
		then Entitlements.passOfCollection(structure.collection)
		else nil
	if pass then
		return `comes with the {pass.displayName} pass`
	end
	if structure.trophy then
		return "is earned by coming through this disaster with nothing broken"
	end
	local tier = BunkerTierCatalog[structure.unlockTier]
	if structure.unlockTier > 1 and structure.unlockLayer > 0 then
		return `needs a {tier.displayName} and layer {structure.unlockLayer + 1}`
	elseif structure.unlockTier > 1 then
		return `needs a {tier.displayName}`
	end
	return `needs layer {structure.unlockLayer + 1}`
end

-- How much damage a structure of this tier can take.
function BunkerLayout.durability(structureId: string, tier: number): number
	return Tiers.durability(byId[structureId], tier)
end

function BunkerLayout.back(rotation: number): (number, number)
	return BACK[rotation][1], BACK[rotation][2]
end

-- Size in cells after turning.
function BunkerLayout.footprint(structure: Structure, rotation: number): (number, number, number)
	local cells = structure.sizeCells
	if rotation % 2 == 1 then
		return cells.z, cells.y, cells.x
	end
	return cells.x, cells.y, cells.z
end

function BunkerLayout.new(isOpen: (index: number) -> boolean): BunkerLayout
	local placements: { [number]: Placement } = {}
	local occupied: { [number]: number } = {} -- Slot key to placement id.
	local count = 0
	local lastId = 0

	local function open(x: number, y: number, z: number): boolean
		return Grid.contains(size, x, y, z) and isOpen(Grid.toIndex(size, x, y, z))
	end

	local function eachCell(placement: Placement, visit: (x: number, y: number, z: number) -> ())
		local width, height, depth =
			BunkerLayout.footprint(byId[placement.structureId], placement.rotation)
		for x = placement.x, placement.x + width - 1 do
			for y = placement.y, placement.y + height - 1 do
				for z = placement.z, placement.z + depth - 1 do
					visit(x, y, z)
				end
			end
		end
	end

	local function taken(key: number, ignoredId: number?): boolean
		return builtIn[key] == true or (occupied[key] ~= nil and occupied[key] ~= ignoredId)
	end

	-- Whether the structure would stay up. Something that is about to go does not count: a
	-- structure by id, and a solid cell by position.
	local function supportError(placement: Placement, goingId: number?, goingCell: number?): string?
		local structure = byId[placement.structureId]
		local problem: string? = nil

		local function solid(x: number, y: number, z: number): boolean
			if open(x, y, z) then
				return false
			end
			-- Bedrock surrounds the grid.
			return not Grid.contains(size, x, y, z) or Grid.toIndex(size, x, y, z) ~= goingCell
		end

		if structure.needsFloor then
			local _, height = BunkerLayout.footprint(structure, placement.rotation)
			local bottom = placement.y + height - 1
			eachCell(placement, function(x, y, z)
				if
					y == bottom
					and not solid(x, y + 1, z)
					and not taken(slotKey(x, y, z, "Floor", 0), goingId)
				then
					problem = "needs a floor under it"
				end
			end)
		end
		if structure.slot == "Mount" then
			local side = placement.rotation
			local dx, dz = BunkerLayout.back(side)
			local wall = occupied[slotKey(placement.x, placement.y, placement.z, "Wall", side)]
			local hasWall = wall ~= nil and wall ~= goingId
			if not hasWall and not solid(placement.x + dx, placement.y, placement.z + dz) then
				problem = "needs rock or a wall behind it"
			end
		end
		return problem
	end

	-- The structures in one cell, without repeats.
	local function inCell(x: number, y: number, z: number): { Placement }
		local found: { Placement } = {}
		if Grid.contains(size, x, y, z) then
			local first = Grid.toIndex(size, x, y, z) * SLOTS_PER_CELL
			for key = first, first + SLOTS_PER_CELL - 1 do
				local id = occupied[key]
				if id then
					table.insert(found, placements[id])
				end
			end
		end
		return found
	end

	local function placeError(
		structureId: string,
		x: number,
		y: number,
		z: number,
		rotation: number,
		movingId: number?
	): string?
		local structure = byId[structureId]
		if not structure then
			return "unknown structure"
		end
		if rotation ~= 0 and rotation ~= 1 and rotation ~= 2 and rotation ~= 3 then
			return "invalid rotation"
		end
		if not Grid.contains(size, x, y, z) then
			return "outside the plot"
		end
		if not movingId and count >= BuildConfig.maxStructures then
			return `this bunker already has {BuildConfig.maxStructures} structures`
		end

		local candidate: Placement = {
			id = 0,
			structureId = structureId,
			x = x,
			y = y,
			z = z,
			rotation = rotation,
			tier = 1,
			paint = 0,
		}
		local problem: string? = nil
		eachCell(candidate, function(cx, cy, cz)
			if problem then
				return
			end
			if not Grid.contains(size, cx, cy, cz) then
				problem = "outside the plot"
			elseif not open(cx, cy, cz) then
				problem = "dig this space out first"
			elseif noBuild[Grid.toIndex(size, cx, cy, cz)] then
				problem = "keep the entrance clear"
			elseif taken(slotKey(cx, cy, cz, structure.slot, rotation), movingId) then
				problem = IN_THE_WAY
			elseif structure.needsOpenAbove and not open(cx, cy - 1, cz) then
				problem = "dig out the space above first"
			end
		end)
		return problem or supportError(candidate, movingId, nil)
	end

	-- Anything held up by a structure shares a cell with it.
	local function removeError(id: number): string?
		local placement = placements[id]
		if not placement then
			return "it is no longer there"
		end
		local problem: string? = nil
		eachCell(placement, function(x, y, z)
			for _, other in inCell(x, y, z) do
				if other.id ~= id and supportError(other, id, nil) then
					problem = `it holds up a {byId[other.structureId].displayName}`
				end
			end
		end)
		return problem
	end

	local function digError(x: number, y: number, z: number): string?
		local going = Grid.toIndex(size, x, y, z)
		local nearby = inCell(x, y - 1, z)
		for side = 0, 3 do
			local dx, dz = BunkerLayout.back(side)
			for _, other in inCell(x + dx, y, z + dz) do
				table.insert(nearby, other)
			end
		end
		for _, other in nearby do
			if supportError(other, nil, going) then
				return `it holds up a {byId[other.structureId].displayName}`
			end
		end
		return nil
	end

	local function add(placement: Placement)
		assert(not placements[placement.id], "placement id is in use")
		local slot = byId[placement.structureId].slot
		placements[placement.id] = table.clone(placement)
		lastId = math.max(lastId, placement.id)
		count += 1
		eachCell(placement, function(x, y, z)
			occupied[slotKey(x, y, z, slot, placement.rotation)] = placement.id
		end)
	end

	local function remove(id: number)
		local placement = assert(placements[id], "no such placement")
		local slot = byId[placement.structureId].slot
		eachCell(placement, function(x, y, z)
			occupied[slotKey(x, y, z, slot, placement.rotation)] = nil
		end)
		placements[id] = nil
		count -= 1
	end

	local function restyle(id: number, tier: number, paint: number)
		local placement = assert(placements[id], "no such placement")
		placement.tier = tier
		placement.paint = paint
	end

	local function get(id: number): Placement?
		local placement = placements[id]
		return if placement then table.clone(placement) else nil
	end

	local function all(): { Placement }
		local list: { Placement } = {}
		for _, placement in placements do
			table.insert(list, table.clone(placement))
		end
		table.sort(list, function(a: Placement, b: Placement)
			return a.id < b.id
		end)
		return list
	end

	local function encode(): string
		local records: { LayoutCodec.Record } = {}
		for _, placement in all() do
			table.insert(records, {
				structureId = placement.structureId,
				cell = Grid.toIndex(size, placement.x, placement.y, placement.z),
				rotation = placement.rotation,
				tier = placement.tier,
				paint = placement.paint,
			})
		end
		return LayoutCodec.encode(records)
	end

	return {
		get = get,
		all = all,
		placeError = placeError,
		removeError = removeError,
		digError = digError,
		add = add,
		remove = remove,
		restyle = restyle,
		nextId = function(): number
			return lastId + 1
		end,
		hasWall = function(x: number, y: number, z: number, side: number): boolean
			return occupied[slotKey(x, y, z, "Wall", side)] ~= nil
		end,
		hasBody = function(x: number, y: number, z: number): boolean
			return noBuild[Grid.toIndex(size, x, y, z)] == true
				or taken(slotKey(x, y, z, "Body", 0), nil)
		end,
		encode = encode,
	}
end

-- Reads a saved layout into placements. An empty string means a bunker that was never saved, which
-- gets the starter furniture. Returns nil and a reason when it cannot be read in full, and the
-- caller must then leave the save alone. The placements still need placeError and add.
function BunkerLayout.read(text: string): ({ Placement }?, string?)
	local placements: { Placement } = {}
	if text == "" then
		for id, entry in WorldConfig.starterStructures do
			table.insert(placements, {
				id = id,
				structureId = entry.id,
				x = entry.x,
				y = entry.y,
				z = entry.z,
				rotation = entry.rotation,
				tier = 1,
				paint = 0,
			})
		end
		return placements, nil
	end

	local records, reason = LayoutCodec.decode(text)
	if not records then
		return nil, reason
	end
	for id, record in records do
		local structure = byId[record.structureId]
		if not structure then
			return nil, `unknown structure "{record.structureId}"`
		end
		if record.tier > 1 and not Tiers.get(structure, record.tier) then
			return nil, `unknown tier {record.tier}`
		end
		local x, y, z = Grid.fromIndex(size, record.cell)
		table.insert(placements, {
			id = id,
			structureId = record.structureId,
			x = x,
			y = y,
			z = z,
			rotation = record.rotation,
			tier = record.tier,
			paint = record.paint,
		})
	end
	return placements, nil
end

return BunkerLayout
