--!strict
-- Who may change a plot, and which cells may be dug. The server decides with these; a client may
-- use them to preview an answer.

local Grid = require("./Grid")

export type Access = { ownerUserId: number?, builders: { [number]: boolean } }

local NEIGHBORS = {
	{ 1, 0, 0 },
	{ -1, 0, 0 },
	{ 0, 1, 0 },
	{ 0, -1, 0 },
	{ 0, 0, 1 },
	{ 0, 0, -1 },
}

local PlotRules = {}

function PlotRules.canBuild(access: Access, userId: number): boolean
	if access.ownerUserId == nil then
		return false
	end
	return access.ownerUserId == userId or access.builders[userId] == true
end

-- Calls `visit` with each cell that shares a face with this one and is inside the grid.
function PlotRules.eachNeighbor(
	size: Grid.Size,
	x: number,
	y: number,
	z: number,
	visit: (x: number, y: number, z: number) -> ()
)
	for _, offset in NEIGHBORS do
		local nx, ny, nz = x + offset[1], y + offset[2], z + offset[3]
		if Grid.contains(size, nx, ny, nz) then
			visit(nx, ny, nz)
		end
	end
end

-- Returns why a cell cannot be dug, or nil when it can. Coordinates may come from a client.
function PlotRules.digError(
	size: Grid.Size,
	isOpen: (index: number) -> boolean,
	isProtected: (index: number) -> boolean,
	x: any,
	y: any,
	z: any
): string?
	if not Grid.contains(size, x, y, z) then
		return "outside the plot"
	end
	local index = Grid.toIndex(size, x, y, z)
	if isOpen(index) then
		return "already dug"
	end
	if isProtected(index) then
		return "holds up the starter bunker"
	end

	local reachable = false
	PlotRules.eachNeighbor(size, x, y, z, function(nx, ny, nz)
		reachable = reachable or isOpen(Grid.toIndex(size, nx, ny, nz))
	end)
	return if reachable then nil else "not next to open space"
end

return PlotRules
