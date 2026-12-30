--!strict
-- Builds everything on the surface that does not belong to a plot: ground, roads, hub and scenery.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local PlotLayout = require(ReplicatedStorage.Shared.Util.PlotLayout)
local Kit = require(script.Parent.Kit)

type Rect = PlotLayout.Rect

local GROUND_THICKNESS = 8
local palette = WorldConfig.palette

local SurfaceBuilder = {}

local function slab(
	parent: Instance,
	rect: Rect,
	top: number,
	thickness: number,
	name: string,
	color: string
)
	Kit.part(
		parent,
		Vector3.new(rect.x1 - rect.x0, thickness, rect.z1 - rect.z0),
		CFrame.new((rect.x0 + rect.x1) / 2, top - thickness / 2, (rect.z0 + rect.z1) / 2),
		{ name = name, color = color }
	)
end

local function plotRects(): { Rect }
	local rects = {}
	for _, site in WorldConfig.plots do
		local width = GameConfig.plotCells.x * GameConfig.cellSizeStuds
		local depth = GameConfig.plotCells.z * GameConfig.cellSizeStuds
		table.insert(rects, PlotLayout.siteRect(site, width, depth))
	end
	return rects
end

local function buildGround(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Ground"

	local half = WorldConfig.groundHalfStuds
	local whole = PlotLayout.centeredRect(0, 0, half * 2, half * 2)
	for _, rect in PlotLayout.subtract(whole, plotRects()) do
		slab(folder, rect, 0, GROUND_THICKNESS, "Grass", palette.grass)
	end

	-- Slightly different heights, so crossing surfaces do not flicker.
	local length = WorldConfig.playAreaHalfStuds * 2
	for _, center in WorldConfig.roadCenters do
		local width = WorldConfig.roadWidthStuds
		slab(
			folder,
			PlotLayout.centeredRect(0, center, length, width),
			0.1,
			0.2,
			"Road",
			palette.road
		)
		slab(
			folder,
			PlotLayout.centeredRect(center, 0, width, length),
			0.12,
			0.2,
			"Road",
			palette.road
		)
	end
	local outerRoad = WorldConfig.roadCenters[#WorldConfig.roadCenters]
	slab(folder, PlotLayout.centeredRect(0, 0, outerRoad * 2, 14), 0.14, 0.2, "Path", palette.road)
	slab(folder, PlotLayout.centeredRect(0, 0, 14, outerRoad * 2), 0.16, 0.2, "Path", palette.road)

	local wallAt = WorldConfig.playAreaHalfStuds
	for i = 0, 3 do
		local wall = Kit.part(
			folder,
			Vector3.new(wallAt * 2, 200, 4),
			CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 100, wallAt),
			{ name = "EdgeWall", color = palette.rock, transparency = 1 }
		)
		wall.CanQuery = false
		wall.CastShadow = false
	end
	folder.Parent = parent
end

local function buildSirenTower(parent: Instance)
	local tower = Kit.model(parent, "SirenTower")
	Kit.disc(tower, 9, 2, CFrame.new(), { name = "Base", color = palette.concrete })
	for i = 0, 3 do
		Kit.part(
			tower,
			Vector3.new(1.4, 40, 1.4),
			CFrame.Angles(0, (i + 0.5) * math.pi / 2, 0)
				* CFrame.new(0, 21, 3.6)
				* CFrame.Angles(-0.06, 0, 0),
			{ name = "Leg", color = palette.darkMetal }
		)
	end
	for _, height in { 12, 24, 36 } do
		Kit.part(tower, Vector3.new(7, 0.8, 7), CFrame.new(0, height, 0), {
			name = "Brace",
			color = palette.hazard,
		})
	end
	Kit.disc(tower, 7, 1.4, CFrame.new(0, 41, 0), { name = "Deck", color = palette.darkMetal })
	for i = 0, 3 do
		Kit.part(
			tower,
			Vector3.new(4, 3.4, 5),
			CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 45, -4),
			{ name = "Horn", color = "#E4572E" }
		)
	end
	Kit.disc(tower, 2.2, 3, CFrame.new(0, 47, 0), {
		name = "Beacon",
		color = "#FF7A59",
		material = Enum.Material.Neon,
		decoration = true,
	})
end

-- Each function fits a 36 x 24 pad and faces -Z.
local stationShapes: { [string]: (model: Model, base: CFrame, color: string) -> () } = {
	ToolShop = function(model, base, color)
		Kit.part(
			model,
			Vector3.new(24, 12, 1),
			base * CFrame.new(0, 6, 9),
			{ color = palette.wood }
		)
		Kit.part(model, Vector3.new(20, 4, 3), base * CFrame.new(0, 2, -2), {
			name = "Counter",
			color = palette.wood,
		})
		for _, x in { -11.5, 11.5 } do
			Kit.part(
				model,
				Vector3.new(1, 12, 1),
				base * CFrame.new(x, 6, -5),
				{ color = palette.darkMetal }
			)
		end
		for i = 0, 5 do
			Kit.part(
				model,
				Vector3.new(4.4, 0.8, 18),
				base * CFrame.new(-11 + i * 4.4, 13, 1) * CFrame.Angles(-0.12, 0, 0),
				{ name = "Awning", color = if i % 2 == 0 then color else palette.cream }
			)
		end
	end,

	ResourceExchange = function(model, base, color)
		Kit.part(
			model,
			Vector3.new(26, 13, 1),
			base * CFrame.new(0, 6.5, 9),
			{ color = palette.concrete }
		)
		for _, x in { -13, 13 } do
			Kit.part(
				model,
				Vector3.new(1, 13, 16),
				base * CFrame.new(x, 6.5, 1.5),
				{ color = palette.concrete }
			)
		end
		Kit.part(
			model,
			Vector3.new(29, 1.4, 19),
			base * CFrame.new(0, 13.7, 1.5),
			{ name = "Roof", color = color }
		)
		Kit.disc(
			model,
			4,
			0.8,
			base * CFrame.new(0, 1, -1),
			{ name = "Scale", color = palette.darkMetal }
		)
		Kit.crate(model, base * CFrame.new(-8.5, 1, 4), 5)
		Kit.crate(model, base * CFrame.new(-8.5, 6, 4) * CFrame.Angles(0, 0.3, 0), 3.6)
		Kit.crate(model, base * CFrame.new(8.5, 1, 4), 5)
	end,

	Tutorial = function(model, base, color)
		Kit.part(
			model,
			Vector3.new(20, 9, 0.8),
			base * CFrame.new(0, 7, 8),
			{ name = "Board", color = "#2F5D50" }
		)
		for _, x in { -10.5, 10.5 } do
			Kit.part(
				model,
				Vector3.new(1, 13, 1),
				base * CFrame.new(x, 6.5, 8),
				{ color = palette.wood }
			)
		end
		Kit.part(
			model,
			Vector3.new(26, 1, 8),
			base * CFrame.new(0, 13.3, 6.5) * CFrame.Angles(-0.2, 0, 0),
			{
				name = "Roof",
				color = color,
			}
		)
		for _, x in { -6, 6 } do
			for _, z in { -5, 0 } do
				Kit.part(model, Vector3.new(8, 1, 2), base * CFrame.new(x, 2.4, z), {
					name = "Bench",
					color = palette.wood,
				})
			end
		end
	end,

	BunkerShowcase = function(model, base, color)
		for i, x in { -11, 0, 11 } do
			local height = if i == 2 then 4 else 2.4
			Kit.disc(
				model,
				4.4,
				height,
				base * CFrame.new(x, 1, 2),
				{ name = "Pedestal", color = palette.concrete }
			)
			Kit.disc(model, 3.6, 0.4, base * CFrame.new(x, 1 + height, 2), {
				name = "PedestalGlow",
				color = color,
				material = Enum.Material.Neon,
				decoration = true,
			})
		end
		Kit.part(
			model,
			Vector3.new(30, 12, 1),
			base * CFrame.new(0, 7, 9),
			{ name = "Backdrop", color = palette.darkMetal }
		)
	end,
}

local function buildHub(parent: Instance): SpawnLocation
	local hub = Instance.new("Folder")
	hub.Name = "Hub"

	Kit.disc(hub, WorldConfig.plazaRadiusStuds, 0.2, CFrame.new(0, 0.1, 0), {
		name = "Plaza",
		color = palette.plaza,
	})
	buildSirenTower(hub)
	for i = 0, 7 do
		local turn = CFrame.Angles(0, (i + 0.5) * math.pi / 4, 0)
		Kit.lampPost(hub, turn * CFrame.new(0, 0, WorldConfig.plazaRadiusStuds - 4))
	end

	local sign = Kit.model(hub, "WelcomeSign")
	local board =
		Kit.part(sign, Vector3.new(26, 7, 1), CFrame.new(0, 9, 13) * CFrame.Angles(0, math.pi, 0), {
			name = "Board",
			color = palette.darkMetal,
		})
	Kit.label(board, "Welcome to Build a Bunker!\nDig in. Build up. Survive.", palette.lamp)
	for _, x in { -10, 10 } do
		Kit.part(
			sign,
			Vector3.new(1, 6, 1),
			board.CFrame * CFrame.new(x, -6, 0),
			{ color = palette.wood }
		)
	end

	for _, station in WorldConfig.stations do
		local base = CFrame.new(station.x, 0, station.z)
			* CFrame.Angles(0, station.facing * math.pi / 2, 0)
		local model = Kit.model(hub, station.id)
		Kit.part(
			model,
			Vector3.new(36, 1, 26),
			base * CFrame.new(0, 0.5, 0),
			{ name = "Pad", color = palette.plaza }
		)
		local buildShape = stationShapes[station.id]
		assert(buildShape, `no shape for station {station.id}`)
		buildShape(model, base, station.colorHex)

		local title = Kit.part(model, Vector3.new(22, 5, 0.8), base * CFrame.new(0, 17.5, 0), {
			name = "Title",
			color = palette.darkMetal,
		})
		for _, x in { -9, 9 } do
			Kit.part(model, Vector3.new(0.8, 3, 0.8), base * CFrame.new(x, 14.5, 0), {
				color = palette.darkMetal,
				decoration = true,
			})
		end
		if station.isOpen then
			Kit.label(title, station.displayName, station.colorHex)
			-- In front of the counter, at the height of a character.
			local spot = Kit.part(model, Vector3.one, base * CFrame.new(0, 4.5, -5), {
				name = "PromptSpot",
				color = palette.darkMetal,
				transparency = 1,
				decoration = true,
			})
			Kit.prompt(spot, station.displayName, "Open", station.id)
		else
			Kit.label(title, `{station.displayName}\nOpening soon`, station.colorHex)
		end
	end

	local spawnPad = Kit.spawnPad(hub, CFrame.new(0, 0.2, 36), 10, "#6FC3E8")
	hub.Parent = parent
	return spawnPad
end

local function buildScenery(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Scenery"
	local random = Random.new(WorldConfig.scenerySeed)

	-- Nothing may grow here.
	local blocked = plotRects()
	local length = WorldConfig.groundHalfStuds * 2
	for _, center in WorldConfig.roadCenters do
		table.insert(
			blocked,
			PlotLayout.centeredRect(0, center, length, WorldConfig.roadWidthStuds)
		)
		table.insert(
			blocked,
			PlotLayout.centeredRect(center, 0, WorldConfig.roadWidthStuds, length)
		)
	end
	table.insert(blocked, PlotLayout.centeredRect(0, 0, length, 18))
	table.insert(blocked, PlotLayout.centeredRect(0, 0, 18, length))
	local plaza = WorldConfig.plazaRadiusStuds * 2
	table.insert(blocked, PlotLayout.centeredRect(0, 0, plaza, plaza))
	for _, station in WorldConfig.stations do
		table.insert(blocked, PlotLayout.centeredRect(station.x, station.z, 40, 40))
	end

	local function scatter(count: number, half: number, build: (base: CFrame) -> ())
		local placed, tries = 0, 0
		while placed < count and tries < count * 30 do
			tries += 1
			local x, z = random:NextNumber(-half, half), random:NextNumber(-half, half)
			local free = true
			for _, rect in blocked do
				if PlotLayout.containsPoint(rect, x, z, 5) then
					free = false
					break
				end
			end
			if free then
				placed += 1
				build(CFrame.new(x, 0, z) * CFrame.Angles(0, random:NextNumber(0, math.pi), 0))
			end
		end
	end

	local function tree(base: CFrame)
		Kit.tree(folder, base, random:NextNumber(0.8, 1.4), random:NextNumber() < 0.4)
	end
	scatter(WorldConfig.hubTreeCount, 144, tree)
	scatter(WorldConfig.outerTreeCount, WorldConfig.playAreaHalfStuds + 40, tree)
	scatter(WorldConfig.rockCount, WorldConfig.playAreaHalfStuds, function(base)
		Kit.rock(folder, base, random:NextNumber(0.6, 1.5))
	end)

	local hillsPerSide = 7
	local spacing = WorldConfig.groundHalfStuds * 2 / hillsPerSide
	for side = 0, 3 do
		for i = 1, hillsPerSide do
			local along = (i - 0.5) * spacing - WorldConfig.groundHalfStuds
			Kit.hill(
				folder,
				CFrame.Angles(0, side * math.pi / 2, 0)
					* CFrame.new(along, -2, WorldConfig.groundHalfStuds - 10)
					* CFrame.Angles(0, random:NextNumber(0, math.pi), 0),
				random:NextNumber(110, 150),
				random:NextNumber(36, 80)
			)
		end
	end
	folder.Parent = parent
end

-- Returns the hub's spawn pad.
function SurfaceBuilder.build(parent: Instance): SpawnLocation
	buildGround(parent)
	local spawnPad = buildHub(parent)
	buildScenery(parent)
	return spawnPad
end

return SurfaceBuilder
