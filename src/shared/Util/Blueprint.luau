--!strict
-- A saved room: what stands in a square of blocks on one layer, as text. It holds no prices, because
-- everything is paid for again when it is built.

local GameConfig = require("../Config/GameConfig")
local BunkerLayout = require("./BunkerLayout")
local Grid = require("./Grid")
local LayoutCodec = require("./LayoutCodec")

export type Piece = {
	structureId: string,
	x: number,
	y: number,
	z: number,
	rotation: number,
	paint: number,
}

local size = GameConfig.plotCells

local Blueprint = { SIDE = 5 }

local HALF = Blueprint.SIDE // 2

-- The pieces that lie completely inside the square around a cell. Returns nil when there are none.
function Blueprint.capture(
	placements: { BunkerLayout.Placement },
	x: number,
	y: number,
	z: number
): (string?, number)
	local records: { LayoutCodec.Record } = {}
	for _, placement in placements do
		local structure = BunkerLayout.structure(placement.structureId)
		if not structure or placement.y ~= y or structure.sizeCells.y ~= 1 then
			continue
		end
		local width, _, depth = BunkerLayout.footprint(structure, placement.rotation)
		local dx, dz = placement.x - (x - HALF), placement.z - (z - HALF)
		if
			dx >= 0
			and dz >= 0
			and dx + width <= Blueprint.SIDE
			and dz + depth <= Blueprint.SIDE
		then
			table.insert(records, {
				structureId = placement.structureId,
				cell = Grid.toIndex(size, dx, 0, dz),
				rotation = placement.rotation,
				tier = 1,
				paint = placement.paint,
			})
		end
	end
	if #records == 0 then
		return nil, 0
	end
	return LayoutCodec.encode(records), #records
end

-- Where each piece goes with the square around another cell. Pieces that would leave the plot are left
-- out. Nil when the text cannot be read.
function Blueprint.at(text: string, x: number, y: number, z: number): { Piece }?
	local records = LayoutCodec.decode(text)
	if not records then
		return nil
	end
	local pieces: { Piece } = {}
	for _, record in records do
		local dx, _, dz = Grid.fromIndex(size, record.cell)
		local px, pz = x - HALF + dx, z - HALF + dz
		if BunkerLayout.structure(record.structureId) and Grid.contains(size, px, y, pz) then
			table.insert(pieces, {
				structureId = record.structureId,
				x = px,
				y = y,
				z = pz,
				rotation = record.rotation,
				paint = record.paint,
			})
		end
	end
	return pieces
end

function Blueprint.count(text: string): number
	local records = LayoutCodec.decode(text)
	return if records then #records else 0
end

return Blueprint
