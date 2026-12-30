--!strict
-- A small model of a bunker for the showcase, as boxes in cells. It joins neighbouring cells, so that
-- even a large bunker takes few parts.

local GameConfig = require("../Config/GameConfig")
local BunkerLayout = require("./BunkerLayout")
local Grid = require("./Grid")

export type Box = {
	kind: string, -- "Floor", or the category of a structure.
	-- The middle and size in cells. y grows downward from the surface.
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	d: number,
}

local size = GameConfig.plotCells
local FLOOR = 0.12

local Miniature = {}

-- At most `most` boxes. Floors come first, from the top.
function Miniature.boxes(
	isOpen: (x: number, y: number, z: number) -> boolean,
	deepestLayer: number,
	placements: { BunkerLayout.Placement },
	most: number
): { Box }
	local boxes: { Box } = {}
	for y = 0, deepestLayer do
		for z = 0, size.z - 1 do
			local from: number? = nil
			for x = 0, size.x do
				local open = x < size.x and isOpen(x, y, z)
				if open then
					from = from or x
				elseif from then
					if #boxes < most then
						table.insert(boxes, {
							kind = "Floor",
							x = (from + x) / 2,
							y = y + 1 - FLOOR / 2,
							z = z + 0.5,
							w = x - from,
							h = FLOOR,
							d = 1,
						})
					end
					from = nil
				end
			end
		end
	end
	for _, placement in placements do
		local structure = BunkerLayout.structure(placement.structureId)
		if structure and structure.slot == "Body" and #boxes < most then
			local w, h, d = BunkerLayout.footprint(structure, placement.rotation)
			if Grid.contains(size, placement.x, placement.y, placement.z) then
				table.insert(boxes, {
					kind = structure.category,
					x = placement.x + w / 2,
					y = placement.y + h - 0.35 - FLOOR,
					z = placement.z + d / 2,
					w = w * 0.6,
					h = 0.7,
					d = d * 0.6,
				})
			end
		end
	end
	return boxes
end

-- The middle and size of what the boxes take up, in cells.
function Miniature.bounds(boxes: { Box }): (number, number, number, number)
	local minX, maxX = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	for _, box in boxes do
		minX = math.min(minX, box.x - box.w / 2)
		maxX = math.max(maxX, box.x + box.w / 2)
		minZ = math.min(minZ, box.z - box.d / 2)
		maxZ = math.max(maxZ, box.z + box.d / 2)
	end
	if #boxes == 0 then
		return size.x / 2, size.z / 2, size.x, size.z
	end
	return (minX + maxX) / 2, (minZ + maxZ) / 2, maxX - minX, maxZ - minZ
end

return Miniature
