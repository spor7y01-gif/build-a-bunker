--!strict
local BuildCost = require("../../src/shared/Util/BuildCost")
local BunkerLayout = require("../../src/shared/Util/BunkerLayout")
local GameConfig = require("../../src/shared/Config/GameConfig")
local Grid = require("../../src/shared/Util/Grid")
local LayoutCodec = require("../../src/shared/Util/LayoutCodec")
local MaterialCatalog = require("../../src/shared/Config/MaterialCatalog")
local OreField = require("../../src/server/World/OreField")
local StructureCatalog = require("../../src/shared/Config/StructureCatalog")
local WorldConfig = require("../../src/shared/Config/WorldConfig")

local size = GameConfig.plotCells

-- A bunker with a hall 6 cells long at layer 5, two layers high at one end. No starter room.
local function newHall()
	local open: { [number]: boolean } = {}
	local function dig(x: number, y: number, z: number)
		open[Grid.toIndex(size, x, y, z)] = true
	end
	for x = 2, 7 do
		for z = 2, 4 do
			dig(x, 5, z)
		end
	end
	dig(2, 4, 2)
	local layout = BunkerLayout.new(function(index)
		return open[index] == true
	end)
	return layout, dig
end

local function put(
	layout: BunkerLayout.BunkerLayout,
	id: string,
	x: number,
	y: number,
	z: number,
	rotation: number?
): number
	local turn = rotation or 0
	local problem = layout.placeError(id, x, y, z, turn)
	assert(not problem, `{id}: {problem}`)
	local number = layout.nextId()
	layout.add({
		id = number,
		structureId = id,
		x = x,
		y = y,
		z = z,
		rotation = turn,
		tier = 1,
		paint = 0,
	})
	return number
end

local function refuses(problem: string?, expected: string)
	assert(problem and string.find(problem, expected, 1, true), `expected "{expected}": {problem}`)
end

return {
	["a cell holds one of each kind and a wall per side"] = function()
		local layout = newHall()
		put(layout, "FloorPanel", 3, 5, 3)
		put(layout, "CeilingPanel", 3, 5, 3)
		put(layout, "Table", 3, 5, 3)
		for side = 0, 3 do
			put(layout, "WallPanel", 3, 5, 3, side)
		end
		refuses(layout.placeError("Stool", 3, 5, 3, 0), "already there")
		refuses(layout.placeError("DoorwayWall", 3, 5, 3, 2), "already there")
		refuses(layout.placeError("FloorPanel", 3, 5, 3, 1), "already there")
	end,

	["structures need open cells inside the plot"] = function()
		local layout = newHall()
		refuses(layout.placeError("Stool", 3, 6, 3, 0), "dig this space")
		refuses(layout.placeError("Stool", 16, 5, 3, 0), "outside")
		refuses(layout.placeError("Stool", 3, 5, 3, 4), "rotation")
		refuses(layout.placeError("Nonsense", 3, 5, 3, 0), "unknown")
	end,

	["turning a large structure turns the cells it covers"] = function()
		local layout = newHall()
		assert(layout.placeError("WaterPurifier", 6, 5, 4, 0) == nil)
		refuses(layout.placeError("WaterPurifier", 7, 5, 4, 0), "dig this space")
		refuses(layout.placeError("WaterPurifier", 6, 5, 4, 1), "dig this space")
		put(layout, "WaterPurifier", 6, 5, 3, 1)
		refuses(layout.placeError("Stool", 6, 5, 4, 0), "already there")
		assert(layout.placeError("Stool", 7, 5, 3, 0) == nil)
	end,

	["furniture needs a floor, and the floor then has to stay"] = function()
		local layout, dig = newHall()
		put(layout, "Table", 4, 5, 3)
		refuses(layout.digError(4, 6, 3), "holds up a Table")
		dig(5, 6, 3)
		refuses(layout.placeError("Stool", 5, 5, 3, 0), "needs a floor")
		local floor = put(layout, "FloorPanel", 5, 5, 3)
		put(layout, "Stool", 5, 5, 3)
		refuses(layout.removeError(floor), "holds up a Stool")
	end,

	["ladders and lamps need rock or a wall behind them"] = function()
		local layout = newHall()
		-- Turned to face each way in the corner at x = 2, z = 2.
		put(layout, "Ladder", 2, 5, 2, 3)
		refuses(layout.digError(1, 5, 2), "holds up a Ladder")
		assert(layout.digError(2, 5, 1) == nil)
		refuses(layout.placeError("WallLamp", 4, 5, 3, 0), "behind it")
		local wall = put(layout, "WallPanel", 4, 5, 3, 0)
		put(layout, "WallLamp", 4, 5, 3, 0)
		refuses(layout.removeError(wall), "holds up a Wall Lamp")
		refuses(layout.placeError("WallLamp", 4, 5, 3, 1), "behind it")
	end,

	["stairs need open space above"] = function()
		local layout = newHall()
		assert(layout.placeError("Stairs", 2, 5, 2, 0) == nil)
		refuses(layout.placeError("Stairs", 3, 5, 2, 0), "space above")
	end,

	["moving ignores the structure itself, and removing frees its cells"] = function()
		local layout = newHall()
		local id = put(layout, "WaterPurifier", 3, 5, 3)
		refuses(layout.placeError("WaterPurifier", 4, 5, 3, 0), "already there")
		assert(layout.placeError("WaterPurifier", 4, 5, 3, 0, id) == nil)
		layout.remove(id)
		assert(layout.get(id) == nil and layout.placeError("Stool", 3, 5, 3, 0) == nil)
	end,

	["the starter furniture fits, and the entrance stays clear"] = function()
		local open = {}
		for _, cell in WorldConfig.starterOpenCells do
			open[Grid.toIndex(size, cell.x, cell.y, cell.z)] = true
		end
		local layout = BunkerLayout.new(function(index)
			return open[index] == true
		end)
		for _, placement in BunkerLayout.read("") :: { BunkerLayout.Placement } do
			put(
				layout,
				placement.structureId,
				placement.x,
				placement.y,
				placement.z,
				placement.rotation
			)
		end
		refuses(layout.placeError("WallPanel", 7, 1, 5, 1), "entrance")
		refuses(layout.placeError("FloorPanel", 7, 1, 7, 0), "already there")
		assert(layout.placeError("Stool", 7, 1, 7, 0) == nil)
	end,

	["a layout survives being saved and read"] = function()
		local layout = newHall()
		put(layout, "FloorPanel", 3, 5, 3)
		local wall = put(layout, "WallPanel", 3, 5, 3, 3)
		put(layout, "WaterPurifier", 5, 5, 2, 1)
		layout.restyle(wall, 3, 10)
		local text = layout.encode()

		local copy = newHall()
		for _, placement in BunkerLayout.read(text) :: { BunkerLayout.Placement } do
			copy.add(placement)
		end
		assert(copy.encode() == text, "changed on the way")
		local restored = copy.get(wall) :: BunkerLayout.Placement
		assert(restored.structureId == "WallPanel" and restored.rotation == 3)
		assert(restored.tier == 3 and restored.paint == 10)
		assert(restored.x == 3 and restored.y == 5 and restored.z == 3)

		-- A bunker whose owner sold everything must not get the starter furniture again.
		local emptied = newHall()
		assert(#(BunkerLayout.read(emptied.encode()) :: any) == 0)
	end,

	["the largest values fit, and a full bunker stays small"] = function()
		local records: { LayoutCodec.Record } = {}
		for i = 1, 600 do
			table.insert(records, {
				structureId = StructureCatalog[i % #StructureCatalog + 1].id,
				cell = 8191,
				rotation = 3,
				tier = 4,
				paint = 31,
			})
		end
		local text = LayoutCodec.encode(records)
		assert(#text < 4200, `{#text} characters`)
		local decoded = LayoutCodec.decode(text) :: { LayoutCodec.Record }
		for i, record in decoded do
			for field, value in records[i] :: any do
				assert((record :: any)[field] == value, field)
			end
		end
	end,

	["damaged, newer and unknown layouts are refused"] = function()
		for _, bad in { "x", "2|Stool|AAAAA", "1|Stool|AAAA", "1||AAAAA", "1|Stool|AA!AA" } do
			local placements, reason = BunkerLayout.read(bad)
			assert(not placements and reason, `accepted {bad}`)
		end
		assert(not BunkerLayout.read("1|Throne|AAAAA"), "accepted an unknown structure")
		assert(BunkerLayout.read("1|Stool|AAAAA"))
	end,

	["selling never returns more than was paid"] = function()
		for _, structure in StructureCatalog do
			local paid = BuildCost.place(structure)
			local tier = 1
			while true do
				local refund = BuildCost.refund(structure, tier)
				assert(refund.cash < paid.cash, structure.id)
				for id, count in refund.materials do
					assert(count <= paid.materials[id], structure.id)
				end
				local step = BuildCost.upgrade(structure, tier)
				if not step then
					break
				end
				paid.cash += step.cash
				for id, count in step.materials do
					paid.materials[id] = (paid.materials[id] or 0) + count
				end
				tier += 1
			end
		end
	end,

	["ore is repeatable, follows its layers and is about as common as configured"] = function()
		local counts: { [string]: number } = {}
		local total = 0
		for seed = 1, 20 do
			for index = 0, Grid.count(size) - 1 do
				local _, y = Grid.fromIndex(size, index)
				local material = OreField.at(MaterialCatalog, seed, index, y)
				assert(material.minLayer <= y, `{material.id} at layer {y}`)
				if y >= 18 then
					total += 1
					counts[material.id] = (counts[material.id] or 0) + 1
				end
			end
		end
		for _, material in MaterialCatalog do
			if material.kind == "ore" then
				local share = counts[material.id] / total
				assert(math.abs(share - material.oreChance) < 0.005, `{material.id}: {share}`)
			end
		end
		assert(
			OreField.at(MaterialCatalog, 5, 7000, 27) == OreField.at(MaterialCatalog, 5, 7000, 27)
		)
	end,
}
