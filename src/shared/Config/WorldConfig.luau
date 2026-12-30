--!strict
-- Where everything on the surface goes, and what a new bunker starts with. Positions are in studs
-- with the hub at the origin. tests/specs/World.luau checks that nothing here overlaps.

-- facing is in quarter turns: 0 looks toward -Z, 1 toward -X, 2 toward +Z and 3 toward +X.
export type PlotSite = { id: number, x: number, z: number, facing: number }
export type StationSite = {
	id: string,
	displayName: string,
	x: number,
	z: number,
	facing: number,
	colorHex: string,
	isOpen: boolean, -- False shows "Opening soon".
}
export type Cell = { x: number, y: number, z: number }

-- One plot per player. To raise server capacity, add plots here and then raise the server size in
-- the Roblox place settings. Players without a plot still spawn in the hub and can visit.
local plots: { PlotSite } = {
	{ id = 1, x = -80, z = -240, facing = 2 },
	{ id = 2, x = 80, z = -240, facing = 2 },
	{ id = 3, x = 240, z = -80, facing = 1 },
	{ id = 4, x = 240, z = 80, facing = 1 },
	{ id = 5, x = 80, z = 240, facing = 0 },
	{ id = 6, x = -80, z = 240, facing = 0 },
	{ id = 7, x = -240, z = 80, facing = 3 },
	{ id = 8, x = -240, z = -80, facing = 3 },
	{ id = 9, x = -240, z = -240, facing = 2 },
	{ id = 10, x = 240, z = -240, facing = 2 },
	{ id = 11, x = 240, z = 240, facing = 0 },
	{ id = 12, x = -240, z = 240, facing = 0 },
}

-- EconomyService looks these up by id. The closed ones are reserved for later phases.
local stations: { StationSite } = {
	{
		id = "ToolShop",
		displayName = "Tool Shop",
		x = 0,
		z = -96,
		facing = 2,
		colorHex = "#F28C38",
		isOpen = true,
	},
	{
		id = "ResourceExchange",
		displayName = "Resource Exchange",
		x = 96,
		z = 0,
		facing = 1,
		colorHex = "#2FB5A8",
		isOpen = true,
	},
	{
		id = "Tutorial",
		displayName = "Survival School",
		x = 0,
		z = 96,
		facing = 0,
		colorHex = "#F2C84B",
		isOpen = false,
	},
	{
		id = "BunkerShowcase",
		displayName = "Bunker Showcase",
		x = -96,
		z = 0,
		facing = 3,
		colorHex = "#8E6BD9",
		isOpen = false,
	},
}

-- Cells that are already dug in every bunker. Layer 0 is just below the surface. The entrance
-- stairs run from z = 3 to z = 5, the starter room is 3 x 3, and the dig site is behind it.
local starterOpenCells: { Cell } = {
	{ x = 7, y = 0, z = 3 },
	{ x = 7, y = 0, z = 4 },
	{ x = 7, y = 0, z = 5 },
	{ x = 7, y = 1, z = 4 },
	{ x = 7, y = 1, z = 5 },
	{ x = 6, y = 1, z = 6 },
	{ x = 7, y = 1, z = 6 },
	{ x = 8, y = 1, z = 6 },
	{ x = 6, y = 1, z = 7 },
	{ x = 7, y = 1, z = 7 },
	{ x = 8, y = 1, z = 7 },
	{ x = 6, y = 1, z = 8 },
	{ x = 7, y = 1, z = 8 },
	{ x = 8, y = 1, z = 8 },
	{ x = 7, y = 1, z = 9 },
	{ x = 6, y = 1, z = 10 },
	{ x = 7, y = 1, z = 10 },
	{ x = 8, y = 1, z = 10 },
}

-- Solid cells that hold up the stairs and the starter room. Nobody can dig them.
local protectedCells: { Cell } = {
	{ x = 7, y = 1, z = 3 },
	{ x = 7, y = 2, z = 4 },
	{ x = 7, y = 2, z = 5 },
	{ x = 6, y = 2, z = 6 },
	{ x = 7, y = 2, z = 6 },
	{ x = 8, y = 2, z = 6 },
	{ x = 6, y = 2, z = 7 },
	{ x = 7, y = 2, z = 7 },
	{ x = 8, y = 2, z = 7 },
	{ x = 6, y = 2, z = 8 },
	{ x = 7, y = 2, z = 8 },
	{ x = 8, y = 2, z = 8 },
}

-- The entrance stairs fill these cells, so nothing can be built in them.
local noBuildCells: { Cell } = {
	{ x = 7, y = 0, z = 3 },
	{ x = 7, y = 0, z = 4 },
	{ x = 7, y = 0, z = 5 },
	{ x = 7, y = 1, z = 4 },
	{ x = 7, y = 1, z = 5 },
}

-- Parts of cells that PlotBuilder already fills. side is a direction in quarter turns, as in
-- StructureCatalog placements.
local builtInSlots: { { x: number, y: number, z: number, slot: string, side: number } } = {
	-- The hazard frame and sign at the dig site.
	{ x = 7, y = 1, z = 9, slot = "Wall", side = 2 },
	{ x = 7, y = 1, z = 10, slot = "Ceiling", side = 0 },
	-- The Sell Box.
	{ x = 8, y = 1, z = 8, slot = "Body", side = 0 },
}
for x = 6, 8 do
	for z = 6, 8 do
		table.insert(builtInSlots, { x = x, y = 1, z = z, slot = "Floor", side = 0 })
		table.insert(builtInSlots, { x = x, y = 1, z = z, slot = "Ceiling", side = 0 })
	end
end

-- Where the owner sells without walking to the hub.
local sellBoxCell: Cell = { x = 8, y = 1, z = 8 }

-- Furniture in a bunker that has never been saved. Players can move or sell it.
local starterStructures: { { id: string, x: number, y: number, z: number, rotation: number } } = {
	{ id = "BunkBed", x = 6, y = 1, z = 7, rotation = 3 },
	{ id = "StorageCrate", x = 8, y = 1, z = 7, rotation = 1 },
}

return table.freeze({
	plots = plots,
	noBuildCells = noBuildCells,
	builtInSlots = builtInSlots,
	starterStructures = starterStructures,
	sellBoxCell = sellBoxCell,
	stations = stations,
	starterOpenCells = starterOpenCells,
	protectedCells = protectedCells,

	-- Thickness of the lawn above layer 0. It is never dug, so the surface stays walkable.
	surfaceCapStuds = 2,

	-- Half the width of the ground, and of the invisible wall that keeps players on it.
	groundHalfStuds = 460,
	playAreaHalfStuds = 336,

	-- Center lines of the roads that cross the map in both directions.
	roadCenters = table.freeze({ -160, 160 }),
	roadWidthStuds = 20,
	plazaRadiusStuds = 44,

	scenerySeed = 7,
	hubTreeCount = 36,
	outerTreeCount = 60,
	rockCount = 30,

	respawnSeconds = 3,

	palette = table.freeze({
		grass = "#5FAE4A",
		lawn = "#78C257",
		road = "#C9AC76",
		plaza = "#CFC4AC",
		concrete = "#A9B4BD",
		darkMetal = "#46525E",
		wood = "#8A5A34",
		leaf = "#4FAE5B",
		leafLight = "#79C94F",
		rock = "#8C97A3",
		bedrock = "#3A3F4B",
		hazard = "#F5B82E",
		lamp = "#FFD98A",
		lampLight = "#FFF0D6",
		steel = "#3E8E8A",
		cream = "#FFF4DC",
	}),
})
