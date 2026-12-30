--!strict
-- Turns world positions into plots and cells, and back. The server and clients share it so that a
-- preview and the finished structure land in the same spot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local PlotLayout = require(ReplicatedStorage.Shared.Util.PlotLayout)

local size = GameConfig.plotCells
local cellStuds = GameConfig.cellSizeStuds
local cap = WorldConfig.surfaceCapStuds
local HALF_CELL = Vector3.one * cellStuds / 2

local PlotSpace = { HALF_CELL_STUDS = cellStuds / 2 }

-- The middle of a plot at surface height, looking out of its gate.
function PlotSpace.originOf(site: { x: number, z: number, facing: number }): CFrame
	return CFrame.new(site.x, 0, site.z) * CFrame.Angles(0, site.facing * math.pi / 2, 0)
end

local origins: { [number]: CFrame } = {}
for _, site in WorldConfig.plots do
	origins[site.id] = PlotSpace.originOf(site)
end

function PlotSpace.origin(plotId: number): CFrame
	return assert(origins[plotId], "no such plot")
end

-- The plot and cell at a world position. The cell is nil on the surface.
function PlotSpace.locate(position: Vector3): (number?, Vector3?)
	local halfX, halfZ = size.x * cellStuds / 2, size.z * cellStuds / 2
	for plotId, origin in origins do
		local point = origin:PointToObjectSpace(position)
		if math.abs(point.X) <= halfX and math.abs(point.Z) <= halfZ then
			local x, y, z = PlotLayout.cellAt(size, cellStuds, cap, point.X, point.Y, point.Z)
			if x and y and z then
				return plotId, Vector3.new(x, y, z)
			end
			return plotId, nil
		end
	end
	return nil, nil
end

function PlotSpace.cellFrame(plotId: number, x: number, y: number, z: number): CFrame
	return origins[plotId] * CFrame.new(PlotLayout.cellCenter(size, cellStuds, cap, x, y, z))
end

-- How far a point is from the nearest side of a cell.
function PlotSpace.distanceToCell(
	plotId: number,
	x: number,
	y: number,
	z: number,
	position: Vector3
): number
	local point = PlotSpace.cellFrame(plotId, x, y, z):PointToObjectSpace(position)
	return (point:Abs() - HALF_CELL):Max(Vector3.zero).Magnitude
end

-- Where a structure's model goes: the middle of the bottom of its cells, turned, and moved back if
-- it stands against a wall.
function PlotSpace.structureFrame(
	plotId: number,
	structureId: string,
	x: number,
	y: number,
	z: number,
	rotation: number
): CFrame
	local structure = assert(BunkerLayout.structure(structureId), "no such structure")
	local width, height, depth = BunkerLayout.footprint(structure, rotation)
	return origins[plotId]
		* CFrame.new(
			(x + width / 2 - size.x / 2) * cellStuds,
			-cap - (y + height) * cellStuds,
			(z + depth / 2 - size.z / 2) * cellStuds
		)
		* CFrame.Angles(0, rotation * math.pi / 2, 0)
		* CFrame.new(0, 0, structure.backOffsetStuds)
end

return PlotSpace
