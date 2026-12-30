--!strict
-- Builds the parts of a plot. `buildSite` makes what is always there: lawn, fence, gate and sign.
-- `buildStarter` makes the bunker entrance and starter room, which exist only while it is owned.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local PlotLayout = require(ReplicatedStorage.Shared.Util.PlotLayout)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Kit = require(script.Parent.Kit)

export type Site = {
	origin: CFrame,
	spawnPad: SpawnLocation,
	-- Closes the stairwell in the lawn while nobody owns the plot.
	hatch: Part,
	setSign: (title: string, colorHex: string) -> (),
}

local palette = WorldConfig.palette
local cellStuds = GameConfig.cellSizeStuds
local width = GameConfig.plotCells.x * cellStuds
local depth = GameConfig.plotCells.z * cellStuds
local halfWidth, halfDepth = width / 2, depth / 2
local cap = WorldConfig.surfaceCapStuds

-- The starter layout in WorldConfig puts the stairs in this column.
local STAIR_COLUMN = 7
local STAIR_X = (STAIR_COLUMN + 0.5) * cellStuds - halfWidth
local HOLE_Z0 = 3 * cellStuds - halfDepth
local HOLE_Z1 = HOLE_Z0 + 2 * cellStuds
local STAIR_Z1 = HOLE_Z0 + 3 * cellStuds
local ROOM_FLOOR_Y = -cap - 2 * cellStuds
local ROOM_CEILING_Y = ROOM_FLOOR_Y + cellStuds
local ROOM_CENTER_Z = STAIR_Z1 + 1.5 * cellStuds
local GATE_WIDTH = 16
local FENCE_POSTS_PER_SIDE = 4

local PlotBuilder = {}

local hole: PlotLayout.Rect = {
	x0 = STAIR_X - cellStuds / 2,
	z0 = HOLE_Z0,
	x1 = STAIR_X + cellStuds / 2,
	z1 = HOLE_Z1,
}

-- True for a local position under the lawn or in the stairwell.
function PlotBuilder.isUnderground(x: number, y: number, z: number): boolean
	local onPlot = math.abs(x) <= halfWidth and math.abs(z) <= halfDepth
	return onPlot and (y < 0 or (y < 8 and PlotLayout.containsPoint(hole, x, z, 1)))
end

local function buildFence(parent: Instance, origin: CFrame)
	local fence = Kit.model(parent, "Boundary")
	local gateLeft, gateRight = STAIR_X - GATE_WIDTH / 2, STAIR_X + GATE_WIDTH / 2

	local function rail(fromX: number, toX: number, side: CFrame, edge: number)
		for _, height in { 1.6, 3.2 } do
			Kit.part(
				fence,
				Vector3.new(toX - fromX, 0.5, 0.4),
				origin * side * CFrame.new((fromX + toX) / 2, height, edge),
				{ name = "Rail", color = palette.cream }
			)
		end
	end
	local function post(x: number, side: CFrame, edge: number, height: number, color: string)
		Kit.part(
			fence,
			Vector3.new(1.2, height, 1.2),
			origin * side * CFrame.new(x, height / 2, edge),
			{ name = "Post", color = color }
		)
	end

	-- Inset, so the fence stands on its owner's land.
	for turn = 0, 3 do
		local side = CFrame.Angles(0, turn * math.pi / 2, 0)
		local half = if turn % 2 == 0 then halfWidth else halfDepth
		local edge = -(if turn % 2 == 0 then halfDepth else halfWidth) + 0.8
		post(-half + 0.8, side, edge, 7, palette.hazard)
		for i = 1, FENCE_POSTS_PER_SIDE - 1 do
			local x = -half + i * half * 2 / FENCE_POSTS_PER_SIDE
			if turn ~= 0 or x < gateLeft or x > gateRight then
				post(x, side, edge, 4.4, palette.wood)
			end
		end
		if turn == 0 then
			rail(-half, gateLeft, side, edge)
			rail(gateRight, half, side, edge)
			post(gateLeft, side, edge, 10, palette.hazard)
			post(gateRight, side, edge, 10, palette.hazard)
		else
			rail(-half, half, side, edge)
		end
	end
end

function PlotBuilder.buildSite(parent: Instance, site: WorldConfig.PlotSite): Site
	local origin = PlotSpace.originOf(site)
	local model = Kit.model(parent, `Plot{site.id}`)

	local lawn = PlotLayout.centeredRect(0, 0, width, depth)
	for _, rect in PlotLayout.subtract(lawn, { hole }) do
		Kit.part(
			model,
			Vector3.new(rect.x1 - rect.x0, cap, rect.z1 - rect.z0),
			origin * CFrame.new((rect.x0 + rect.x1) / 2, -cap / 2, (rect.z0 + rect.z1) / 2),
			{ name = "Lawn", color = palette.lawn }
		)
	end
	local hatch = Kit.part(
		model,
		Vector3.new(hole.x1 - hole.x0, cap, hole.z1 - hole.z0),
		origin * CFrame.new(STAIR_X, -cap / 2, (HOLE_Z0 + HOLE_Z1) / 2),
		{ name = "Hatch", color = palette.lawn }
	)

	local pathLength = HOLE_Z0 + halfDepth
	Kit.part(
		model,
		Vector3.new(cellStuds, 0.2, pathLength),
		origin * CFrame.new(STAIR_X, 0.02, -halfDepth + pathLength / 2),
		{ name = "Path", color = palette.road }
	)

	-- Bedrock around the whole dig volume: no player can dig or fall out of a plot.
	local gridHeight = GameConfig.plotCells.y * cellStuds
	local middleY = -cap - gridHeight / 2
	local shell = Kit.model(model, "Bedrock")
	for _, side in { -1, 1 } do
		Kit.part(
			shell,
			Vector3.new(1, gridHeight, depth + 2),
			origin * CFrame.new(side * (halfWidth + 0.5), middleY, 0),
			{ name = "Side", color = palette.bedrock }
		)
		Kit.part(
			shell,
			Vector3.new(width, gridHeight, 1),
			origin * CFrame.new(0, middleY, side * (halfDepth + 0.5)),
			{ name = "Side", color = palette.bedrock }
		)
	end
	Kit.part(
		shell,
		Vector3.new(width + 2, 1, depth + 2),
		origin * CFrame.new(0, -cap - gridHeight - 0.5, 0),
		{ name = "Floor", color = palette.bedrock }
	)

	buildFence(model, origin)

	local sign = Kit.model(model, "OwnerSign")
	local signBase = origin * CFrame.new(STAIR_X + GATE_WIDTH / 2 + 9, 0, -halfDepth + 2.4)
	for _, x in { -5.5, 5.5 } do
		Kit.part(sign, Vector3.new(0.8, 9, 0.8), signBase * CFrame.new(x, 4.5, 0.6), {
			name = "SignPost",
			color = palette.wood,
		})
	end
	local board = Kit.part(sign, Vector3.new(14, 5, 0.6), signBase * CFrame.new(0, 7, 0), {
		name = "Board",
		color = palette.darkMetal,
	})
	local label = Kit.label(board, "", palette.cream)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PlotPrompt"
	prompt.ObjectText = `Plot {site.id}`
	prompt.ActionText = "Who can build here"
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("PlotId", site.id)
	prompt.Parent = board

	-- Turned to face the bunker entrance.
	local spawnPad = Kit.spawnPad(
		model,
		origin * CFrame.new(STAIR_X, 0.1, -halfDepth + 10) * CFrame.Angles(0, math.pi, 0),
		7,
		"#6FC3E8"
	)

	return {
		origin = origin,
		spawnPad = spawnPad,
		hatch = hatch,
		setSign = function(title: string, colorHex: string)
			label.Text = title
			label.TextColor3 = Color3.fromHex(colorHex)
		end,
	}
end

local function buildEntrance(parent: Instance, origin: CFrame)
	local entrance = Kit.model(parent, "Entrance")
	local length = HOLE_Z1 - HOLE_Z0
	local middleZ = (HOLE_Z0 + HOLE_Z1) / 2
	local function add(
		size: Vector3,
		x: number,
		y: number,
		z: number,
		name: string,
		color: string
	): Part
		return Kit.part(
			entrance,
			size,
			origin * CFrame.new(STAIR_X + x, y, z),
			{ name = name, color = color }
		)
	end

	for _, side in { -1, 1 } do
		add(
			Vector3.new(1.5, 10, length + 1.5),
			side * 4.75,
			5,
			middleZ + 0.75,
			"Wall",
			palette.concrete
		)
		add(Vector3.new(2, 11, 1.5), side * 5, 5.5, HOLE_Z0 - 0.75, "DoorFrame", palette.hazard)
	end
	add(Vector3.new(8, 10, 1.5), 0, 5, HOLE_Z1 + 0.75, "Wall", palette.concrete)
	add(Vector3.new(13, 1.5, length + 4), 0, 10.75, middleZ + 0.5, "Roof", palette.darkMetal)
	local lintel = add(Vector3.new(13, 2.4, 1), 0, 12.7, HOLE_Z0 - 1, "Lintel", palette.hazard)
	Kit.label(lintel, "BUNKER", palette.darkMetal)
	Kit.disc(entrance, 1.1, 5, origin * CFrame.new(STAIR_X + 3.6, 11.5, HOLE_Z1 - 2), {
		name = "VentPipe",
		color = palette.concrete,
	})
	Kit.lamp(entrance, origin * CFrame.new(STAIR_X, 9.6, middleZ), 20)

	-- Players walk on one hidden ramp. The visible steps do not collide, which keeps climbing smooth.
	local top = Vector3.new(STAIR_X, 0, HOLE_Z0)
	local bottom = Vector3.new(STAIR_X, ROOM_FLOOR_Y, STAIR_Z1)
	local ramp = Kit.part(
		entrance,
		Vector3.new(cellStuds, 1, (bottom - top).Magnitude),
		origin * CFrame.lookAt((top + bottom) / 2, bottom) * CFrame.new(0, -0.5, 0),
		{ name = "Ramp", color = palette.concrete, transparency = 1 }
	)
	ramp.CastShadow = false
	local steps = 12
	local run, rise = (STAIR_Z1 - HOLE_Z0) / steps, -ROOM_FLOOR_Y / steps
	for i = 0, steps - 1 do
		Kit.part(
			entrance,
			Vector3.new(cellStuds, rise * 2, run),
			origin * CFrame.new(STAIR_X, -rise * (i + 1.35), HOLE_Z0 + run * (i + 0.5)),
			{
				name = "Step",
				color = if i % 2 == 0 then palette.concrete else palette.rock,
				decoration = true,
			}
		)
	end
end

local function buildRoom(parent: Instance, origin: CFrame)
	local room = Kit.model(parent, "StarterRoom")
	local center = origin * CFrame.new(STAIR_X, ROOM_FLOOR_Y, ROOM_CENTER_Z)
	local span = 3 * cellStuds

	Kit.part(room, Vector3.new(span, 0.4, span), center * CFrame.new(0, 0.2, 0), {
		name = "Floor",
		color = palette.concrete,
	})
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local offset = span / 2 - 0.6
			Kit.part(
				room,
				Vector3.new(1.2, cellStuds, 1.2),
				center * CFrame.new(x * offset, cellStuds / 2, z * offset),
				{ name = "Pillar", color = palette.steel }
			)
		end
	end
	for _, z in { -8, 0, 8 } do
		Kit.part(room, Vector3.new(span, 0.7, 1), center * CFrame.new(0, cellStuds - 0.35, z), {
			name = "Beam",
			color = palette.steel,
			decoration = true,
		})
	end
	Kit.lamp(room, center * CFrame.new(0, cellStuds - 1, 0), 30)
end

local function buildDigSite(parent: Instance, origin: CFrame)
	local site = Kit.model(parent, "DigSite")
	local frontZ = ROOM_CENTER_Z + 1.5 * cellStuds
	local front = origin * CFrame.new(STAIR_X, ROOM_FLOOR_Y, frontZ)
	for _, x in { -1, 1 } do
		Kit.part(
			site,
			Vector3.new(0.8, cellStuds, 0.8),
			front * CFrame.new(x * 3.6, cellStuds / 2, 0.4),
			{
				name = "Frame",
				color = palette.hazard,
			}
		)
	end
	local sign = Kit.part(
		site,
		Vector3.new(cellStuds, 1.4, 0.8),
		front * CFrame.new(0, cellStuds - 0.7, 0.4),
		{
			name = "DigSign",
			color = palette.hazard,
		}
	)
	Kit.label(sign, "DIG HERE", palette.darkMetal)
	Kit.lamp(site, origin * CFrame.new(STAIR_X, ROOM_CEILING_Y - 0.4, frontZ + 1.5 * cellStuds), 24)
end

-- Where the owner sells what they dug. MenuController opens the exchange when it is used.
local function buildSellBox(parent: Instance, origin: CFrame, plotId: number)
	local cell = WorldConfig.sellBoxCell
	local model = Kit.model(parent, "SellBox")
	local base = origin
		* CFrame.new(
			(cell.x + 0.5) * cellStuds - halfWidth,
			ROOM_FLOOR_Y + 0.4,
			(cell.z + 0.5) * cellStuds - halfDepth
		)
	Kit.crate(model, base, 4)
	local sign = Kit.part(model, Vector3.new(4, 1.6, 0.4), base * CFrame.new(0, 5.4, 0), {
		name = "SellSign",
		color = palette.darkMetal,
	})
	Kit.label(sign, "SELL", palette.lamp)
	local prompt = Kit.prompt(sign, "Sell Box", "Sell", "SellBox")
	prompt:SetAttribute("OwnerPlotId", plotId)
end

function PlotBuilder.buildStarter(parent: Instance, origin: CFrame, plotId: number)
	buildEntrance(parent, origin)
	buildRoom(parent, origin)
	buildDigSite(parent, origin)
	buildSellBox(parent, origin, plotId)
end

return PlotBuilder
