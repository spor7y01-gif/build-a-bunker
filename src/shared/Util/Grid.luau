--!strict
-- Converts between plot cells and flat indices. Cells are 0-based: x and z run across the plot,
-- and y is the layer, where 0 is the first layer below the surface.

export type Size = { read x: number, read y: number, read z: number }

local Grid = {}

local function isIndex(value: any, limit: number): boolean
	-- NaN and infinity both fail these comparisons, so they are safe to receive from a client.
	return type(value) == "number" and value >= 0 and value < limit and value % 1 == 0
end

function Grid.contains(size: Size, x: any, y: any, z: any): boolean
	return isIndex(x, size.x) and isIndex(y, size.y) and isIndex(z, size.z)
end

function Grid.count(size: Size): number
	return size.x * size.y * size.z
end

function Grid.toIndex(size: Size, x: number, y: number, z: number): number
	assert(Grid.contains(size, x, y, z), "cell is outside the grid")
	return x + z * size.x + y * size.x * size.z
end

function Grid.fromIndex(size: Size, index: number): (number, number, number)
	assert(isIndex(index, Grid.count(size)), "index is outside the grid")
	local layer = size.x * size.z
	local inLayer = index % layer
	return inLayer % size.x, index // layer, inLayer // size.x
end

return Grid
