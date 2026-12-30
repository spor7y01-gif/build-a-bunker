--!strict
-- Plot geometry without Roblox types. "Local" positions are relative to the middle of the plot at
-- surface height, with -Z toward the front gate.

local Grid = require("./Grid")

export type Rect = { x0: number, z0: number, x1: number, z1: number }
type Site = { x: number, z: number, facing: number }

local PlotLayout = {}

-- cos and sin of a whole number of quarter turns, kept exact.
local COS = { [0] = 1, [1] = 0, [2] = -1, [3] = 0 }
local SIN = { [0] = 0, [1] = 1, [2] = 0, [3] = -1 }

function PlotLayout.toWorld(site: Site, x: number, z: number): (number, number)
	local cos, sin = COS[site.facing], SIN[site.facing]
	return site.x + x * cos + z * sin, site.z - x * sin + z * cos
end

function PlotLayout.toLocal(site: Site, x: number, z: number): (number, number)
	local cos, sin = COS[site.facing], SIN[site.facing]
	local dx, dz = x - site.x, z - site.z
	return dx * cos - dz * sin, dx * sin + dz * cos
end

-- The middle of a cell, in local space.
function PlotLayout.cellCenter(
	size: Grid.Size,
	cellStuds: number,
	capStuds: number,
	x: number,
	y: number,
	z: number
): (number, number, number)
	return (x + 0.5 - size.x / 2) * cellStuds,
		-capStuds - (y + 0.5) * cellStuds,
		(z + 0.5 - size.z / 2) * cellStuds
end

-- The cell that holds a local position, or nil when it is outside the plot's underground.
function PlotLayout.cellAt(
	size: Grid.Size,
	cellStuds: number,
	capStuds: number,
	x: number,
	y: number,
	z: number
): (number?, number?, number?)
	local cx = math.floor(x / cellStuds + size.x / 2)
	local cy = math.floor((-capStuds - y) / cellStuds)
	local cz = math.floor(z / cellStuds + size.z / 2)
	if not Grid.contains(size, cx, cy, cz) then
		return nil, nil, nil
	end
	return cx, cy, cz
end

function PlotLayout.centeredRect(x: number, z: number, width: number, depth: number): Rect
	return { x0 = x - width / 2, z0 = z - depth / 2, x1 = x + width / 2, z1 = z + depth / 2 }
end

-- The ground a plot covers, in world space.
function PlotLayout.siteRect(site: Site, width: number, depth: number): Rect
	if site.facing % 2 == 1 then
		width, depth = depth, width
	end
	return PlotLayout.centeredRect(site.x, site.z, width, depth)
end

function PlotLayout.containsPoint(rect: Rect, x: number, z: number, margin: number?): boolean
	local by = margin or 0
	return x >= rect.x0 - by and x <= rect.x1 + by and z >= rect.z0 - by and z <= rect.z1 + by
end

function PlotLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x0 < b.x1 and b.x0 < a.x1 and a.z0 < b.z1 and b.z0 < a.z1
end

-- Covers `outer` except for `holes`, in few rectangles that do not overlap each other.
function PlotLayout.subtract(outer: Rect, holes: { Rect }): { Rect }
	local edges = { outer.z0, outer.z1 }
	for _, hole in holes do
		for _, edge in { hole.z0, hole.z1 } do
			if edge > outer.z0 and edge < outer.z1 and not table.find(edges, edge) then
				table.insert(edges, edge)
			end
		end
	end
	table.sort(edges)

	local pieces: { Rect } = {}
	for i = 1, #edges - 1 do
		local z0, z1 = edges[i], edges[i + 1]
		local inBand: { Rect } = {}
		for _, hole in holes do
			if hole.z0 < z1 and hole.z1 > z0 then
				table.insert(inBand, hole)
			end
		end
		table.sort(inBand, function(a: Rect, b: Rect)
			return a.x0 < b.x0
		end)

		local x = outer.x0
		for _, hole in inBand do
			if hole.x0 > x then
				table.insert(pieces, { x0 = x, z0 = z0, x1 = math.min(hole.x0, outer.x1), z1 = z1 })
			end
			x = math.max(x, hole.x1)
		end
		if x < outer.x1 then
			table.insert(pieces, { x0 = x, z0 = z0, x1 = outer.x1, z1 = z1 })
		end
	end
	return pieces
end

return PlotLayout
