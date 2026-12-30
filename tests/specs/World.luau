--!strict
local GameConfig = require("../../src/shared/Config/GameConfig")
local Grid = require("../../src/shared/Util/Grid")
local PlotLayout = require("../../src/shared/Util/PlotLayout")
local PlotRules = require("../../src/shared/Util/PlotRules")
local WorldConfig = require("../../src/shared/Config/WorldConfig")

local size = GameConfig.plotCells
local studs = GameConfig.cellSizeStuds
local cap = WorldConfig.surfaceCapStuds

local function area(rect: PlotLayout.Rect): number
	return (rect.x1 - rect.x0) * (rect.z1 - rect.z0)
end

local function siteRects(): { PlotLayout.Rect }
	local rects = {}
	for _, site in WorldConfig.plots do
		table.insert(rects, PlotLayout.siteRect(site, size.x * studs, size.z * studs))
	end
	return rects
end

local function openSet(): { [number]: boolean }
	local open = {}
	for _, cell in WorldConfig.starterOpenCells do
		open[Grid.toIndex(size, cell.x, cell.y, cell.z)] = true
	end
	return open
end

return {
	["plots do not overlap each other, the roads or the hub"] = function()
		local rects = siteRects()
		assert(#rects >= 12, "fewer than 12 plots")
		local blocked = {}
		local far = WorldConfig.groundHalfStuds * 2
		for _, center in WorldConfig.roadCenters do
			table.insert(
				blocked,
				PlotLayout.centeredRect(0, center, far, WorldConfig.roadWidthStuds)
			)
			table.insert(
				blocked,
				PlotLayout.centeredRect(center, 0, WorldConfig.roadWidthStuds, far)
			)
		end
		for _, station in WorldConfig.stations do
			table.insert(blocked, PlotLayout.centeredRect(station.x, station.z, 40, 40))
		end
		local ids = {}
		for i, rect in rects do
			assert(not ids[WorldConfig.plots[i].id], "duplicate plot id")
			ids[WorldConfig.plots[i].id] = true
			for j = i + 1, #rects do
				-- One stud each side holds the bedrock walls.
				local grown =
					{ x0 = rect.x0 - 2, z0 = rect.z0 - 2, x1 = rect.x1 + 2, z1 = rect.z1 + 2 }
				assert(not PlotLayout.overlaps(grown, rects[j]), `plots {i} and {j} overlap`)
			end
			for _, other in blocked do
				assert(not PlotLayout.overlaps(rect, other), `plot {i} is on a road or station`)
			end
			local half = WorldConfig.playAreaHalfStuds
			assert(
				math.max(-rect.x0, rect.x1, -rect.z0, rect.z1) <= half,
				`plot {i} is out of reach`
			)
		end
	end,

	["ground covers everything except the plots"] = function()
		local outer = PlotLayout.centeredRect(0, 0, 920, 920)
		local holes = siteRects()
		local pieces = PlotLayout.subtract(outer, holes)
		local total = 0
		for i, piece in pieces do
			total += area(piece)
			for _, hole in holes do
				assert(not PlotLayout.overlaps(piece, hole), "ground covers a plot")
			end
			for j = i + 1, #pieces do
				assert(not PlotLayout.overlaps(piece, pieces[j]), "ground pieces overlap")
			end
		end
		for _, hole in holes do
			total += area(hole)
		end
		assert(math.abs(total - area(outer)) < 1e-6, "ground has gaps")
	end,

	["world and local positions convert both ways"] = function()
		for facing = 0, 3 do
			local site = { x = 30, z = -70, facing = facing }
			local x, z = PlotLayout.toLocal(site, PlotLayout.toWorld(site, 11, -5))
			assert(x == 11 and z == -5, `facing {facing}`)
		end
		local x, z = PlotLayout.toWorld({ x = 0, z = 0, facing = 1 }, 0, -10)
		assert(x == -10 and z == 0, "facing 1 does not look toward -X")
	end,

	["every plot's gate faces a road"] = function()
		for _, site in WorldConfig.plots do
			local x, z = PlotLayout.toWorld(site, 0, -size.z * studs / 2 - 16)
			local onRoad = false
			for _, center in WorldConfig.roadCenters do
				onRoad = onRoad or math.abs(x - center) <= 10 or math.abs(z - center) <= 10
			end
			assert(onRoad, `plot {site.id}`)
		end
	end,

	["cell centers map back to their cell"] = function()
		for _, cell in { { 0, 0, 0 }, { 15, 31, 15 }, { 7, 1, 9 } } do
			local lx, ly, lz = PlotLayout.cellCenter(size, studs, cap, cell[1], cell[2], cell[3])
			local x, y, z = PlotLayout.cellAt(size, studs, cap, lx, ly, lz)
			assert(x == cell[1] and y == cell[2] and z == cell[3])
		end
		assert(PlotLayout.cellAt(size, studs, cap, 0, 3, 0) == nil, "the surface is not a cell")
		assert(PlotLayout.cellAt(size, studs, cap, 65, -10, 0) == nil, "outside the plot")
	end,

	["the starter bunker is one connected space inside the plot"] = function()
		local open = openSet()
		for _, cell in WorldConfig.protectedCells do
			assert(not open[Grid.toIndex(size, cell.x, cell.y, cell.z)], "a protected cell is open")
		end
		local first = WorldConfig.starterOpenCells[1]
		local reached = { [Grid.toIndex(size, first.x, first.y, first.z)] = true }
		local queue = { first }
		local count = 0
		while #queue > 0 do
			local cell = table.remove(queue) :: WorldConfig.Cell
			count += 1
			PlotRules.eachNeighbor(size, cell.x, cell.y, cell.z, function(x, y, z)
				local index = Grid.toIndex(size, x, y, z)
				if open[index] and not reached[index] then
					reached[index] = true
					table.insert(queue, { x = x, y = y, z = z })
				end
			end)
		end
		assert(count == #WorldConfig.starterOpenCells, "part of the starter bunker is cut off")
	end,

	["only the owner and allowed builders may build"] = function()
		local access: PlotRules.Access = { ownerUserId = 1, builders = { [2] = true } }
		assert(PlotRules.canBuild(access, 1) and PlotRules.canBuild(access, 2))
		assert(not PlotRules.canBuild(access, 3), "a visitor may build")
		assert(not PlotRules.canBuild({ builders = { [2] = true } }, 2), "a vacant plot is open")
	end,

	["digging needs a valid, solid, unprotected cell beside open space"] = function()
		local open = openSet()
		local protected = {}
		for _, cell in WorldConfig.protectedCells do
			protected[Grid.toIndex(size, cell.x, cell.y, cell.z)] = true
		end
		local function try(x: any, y: any, z: any): string?
			return PlotRules.digError(size, function(index)
				return open[index] == true
			end, function(index)
				return protected[index] == true
			end, x, y, z)
		end
		assert(try(7, 1, 11) == nil, "the dig site cannot be dug")
		assert(try(5, 1, 7) == nil, "the starter room cannot be widened")
		assert(try(7, 1, 10) == "already dug")
		assert(try(7, 2, 7) == "holds up the starter bunker")
		assert(try(0, 20, 0) == "not next to open space")
		for _, bad in { -1, 16, 0.5, 0 / 0, math.huge, "7", {} } :: { any } do
			assert(try(bad, 1, 11) == "outside the plot", `accepted {bad}`)
		end
	end,
}
