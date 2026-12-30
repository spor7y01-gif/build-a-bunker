--!strict
-- Pieces that shape a room. Each fits one 8-stud cell. Walls stand against the back (+Z) side of
-- their cell, so turning one in quarter turns puts it on any side.
local Kit = require("./Kit")
local block, wedge, cylinder, truss = Kit.block, Kit.wedge, Kit.cylinder, Kit.truss

local cell = { x = 1, y = 1, z = 1 }
local tiers = { "Timber", "Concrete", "Steel" }

local function stairs(): { Kit.Part }
	-- Characters walk up the hidden slope, which is smoother than bumping up each step. Steps sit half
	-- a stud low so that feet stay close to them all the way up.
	local parts = {
		block("Surface", { 6.4, 0.5, 1 }, { 0, 0.25, -3.5 }, { name = "Step1" }),
	}
	for step = 2, 8 do
		local position = { 0, step - 0.9, step - 4.5 }
		table.insert(parts, block("Surface", { 6.4, 0.8, 1 }, position, { name = `Step{step}` }))
	end
	for _, x in { -3.55, 3.55 } do
		local size, position = { 0.5, 1, 9.6 }, { x, 4, 0 }
		table.insert(parts, block("SurfaceTrim", size, position, { rotation = { -45, 0, 0 } }))
	end
	table.insert(
		parts,
		wedge("Surface", { 6.4, 8, 8 }, { 0, 4, 0 }, { name = "Ramp", hidden = true })
	)
	return parts
end

local function ladder(): { Kit.Part }
	local parts = {
		block("SurfaceTrim", { 0.35, 8, 0.4 }, { -1.3, 4, 3.3 }),
		block("SurfaceTrim", { 0.35, 8, 0.4 }, { 1.3, 4, 3.3 }),
	}
	for rung = 1, 6 do
		table.insert(parts, cylinder("Surface", 0.3, 2.4, "x", { 0, rung * 1.3 - 0.5, 3.3 }))
	end
	table.insert(parts, truss({ 2, 8, 2 }, { 0, 4, 3 }))
	return parts
end

local recipes: { Kit.Recipe } = {
	{
		id = "WallPanel",
		category = "Bunker architecture",
		description = "Solid wall with a skirting rail, a top rail and two ribs.",
		systems = "Construction, structural upgrades",
		kind = "Structure",
		sizeCells = cell,
		variants = tiers,
		parts = {
			block("Surface", { 8, 8, 0.4 }, { 0, 4, 3.8 }, { collide = true }),
			block("SurfaceTrim", { 8, 0.7, 0.2 }, { 0, 0.35, 3.5 }),
			block("SurfaceTrim", { 8, 0.5, 0.2 }, { 0, 7.4, 3.5 }),
			block("SurfaceTrim", { 0.5, 6.45, 0.15 }, { -2.6, 3.925, 3.525 }),
			block("SurfaceTrim", { 0.5, 6.45, 0.15 }, { 2.6, 3.925, 3.525 }),
		},
	},
	{
		id = "DoorwayWall",
		category = "Bunker architecture",
		description = "Wall with an open doorway wide enough for two players.",
		systems = "Construction, structural upgrades",
		kind = "Structure",
		sizeCells = cell,
		variants = tiers,
		parts = {
			block("Surface", { 1.75, 8, 0.4 }, { -3.125, 4, 3.8 }, { collide = true }),
			block("Surface", { 1.75, 8, 0.4 }, { 3.125, 4, 3.8 }, { collide = true }),
			block("Surface", { 4.5, 1.25, 0.4 }, { 0, 7.375, 3.8 }, { collide = true }),
			block("SurfaceTrim", { 0.4, 6.75, 0.3 }, { -2.45, 3.375, 3.45 }),
			block("SurfaceTrim", { 0.4, 6.75, 0.3 }, { 2.45, 3.375, 3.45 }),
			block("SurfaceTrim", { 5.7, 0.5, 0.35 }, { 0, 7, 3.425 }),
		},
	},
	{
		id = "FloorPanel",
		category = "Bunker architecture",
		description = "Flat floor tile with a raised border.",
		systems = "Construction, structural upgrades",
		kind = "Structure",
		sizeCells = cell,
		variants = tiers,
		parts = {
			block("SurfaceTrim", { 8, 0.2, 8 }, { 0, 0.1, 0 }, { collide = true }),
			block("Surface", { 7.6, 0.1, 7.6 }, { 0, 0.2, 0 }),
		},
	},
	{
		id = "CeilingPanel",
		category = "Bunker architecture",
		description = "Ceiling tile carried by two beams.",
		systems = "Construction, structural upgrades",
		kind = "Structure",
		sizeCells = cell,
		variants = tiers,
		parts = {
			block("Surface", { 8, 0.3, 8 }, { 0, 7.85, 0 }, { collide = true }),
			block("SurfaceTrim", { 8, 0.4, 0.6 }, { 0, 7.5, -2 }),
			block("SurfaceTrim", { 8, 0.4, 0.6 }, { 0, 7.5, 2 }),
		},
	},
	{
		id = "SupportPillar",
		category = "Bunker architecture",
		description = "Square post with braced head and foot.",
		systems = "Construction, ceiling support",
		kind = "Structure",
		sizeCells = cell,
		variants = tiers,
		parts = {
			block("Surface", { 1.6, 8, 1.6 }, { 0, 4, 0 }, { collide = true }),
			block("SurfaceTrim", { 2.6, 0.6, 2.6 }, { 0, 0.3, 0 }),
			block("SurfaceTrim", { 3.2, 0.6, 3.2 }, { 0, 7.69, 0 }),
			block(
				"SurfaceTrim",
				{ 0.5, 1.4, 0.5 },
				{ -1.05, 6.85, 0 },
				{ rotation = { 0, 0, 45 } }
			),
			block(
				"SurfaceTrim",
				{ 0.5, 1.4, 0.5 },
				{ 1.05, 6.85, 0 },
				{ rotation = { 0, 0, -45 } }
			),
		},
	},
	{
		id = "Stairs",
		category = "Bunker architecture",
		description = "One-cell flight that climbs from front to back.",
		systems = "Construction, movement",
		kind = "Structure",
		sizeCells = cell,
		variants = tiers,
		parts = stairs(),
	},
	{
		id = "Ladder",
		category = "Bunker architecture",
		description = "Wall ladder that stacks from cell to cell.",
		systems = "Construction, movement",
		kind = "Structure",
		sizeCells = cell,
		variants = tiers,
		parts = ladder(),
	},
	{
		id = "BlastDoor",
		category = "Doors and hatches",
		description = "Heavy hinged door with a wheel lock and hazard-orange frame.",
		systems = "Construction, disasters",
		kind = "Structure",
		sizeCells = cell,
		motions = {
			DoorLeaf = { kind = "Swing", axis = { 0, 1, 0 }, amount = 100 },
		},
		parts = {
			block("Frame", { 1.4, 8, 1.6 }, { -3.3, 4, 0 }, { collide = true }),
			block("Frame", { 1.4, 8, 1.6 }, { 3.3, 4, 0 }, { collide = true }),
			block("Frame", { 5.2, 1.2, 1.6 }, { 0, 7.4, 0 }, { collide = true }),
			block("Trim", { 0.3, 6.75, 0.3 }, { -2.73, 3.4, -0.85 }),
			block("Trim", { 0.3, 6.75, 0.3 }, { 2.73, 3.4, -0.85 }),
			block("Trim", { 5.76, 0.3, 0.3 }, { 0, 6.94, -0.85 }),
			block("Status", { 0.9, 0.3, 0.12 }, { 0, 7.5, -0.84 }, { name = "StatusLight" }),
			-- The hinge comes first so the leaf turns around it.
			cylinder("Metal", 0.4, 6.4, "y", { -2.4, 3.4, -0.35 }, { group = "DoorLeaf" }),
			block(
				"Body",
				{ 4.8, 6.6, 0.6 },
				{ 0.1, 3.4, 0 },
				{ group = "DoorLeaf", collide = true }
			),
			block("Frame", { 4, 0.6, 0.2 }, { 0.2, 1.3, -0.38 }, { group = "DoorLeaf" }),
			block("Frame", { 4, 0.6, 0.2 }, { 0.2, 5.6, -0.38 }, { group = "DoorLeaf" }),
			cylinder("Trim", 1.8, 0.2, "z", { 0.4, 3.4, -0.6 }, { group = "DoorLeaf" }),
			cylinder("Frame", 1.3, 0.24, "z", { 0.4, 3.4, -0.62 }, { group = "DoorLeaf" }),
			block("Trim", { 1.5, 0.22, 0.2 }, { 0.4, 3.4, -0.7 }, { group = "DoorLeaf" }),
			block("Trim", { 0.22, 1.5, 0.2 }, { 0.4, 3.4, -0.71 }, { group = "DoorLeaf" }),
		},
	},
	{
		id = "WallLamp",
		category = "Bunker architecture",
		description = "Caged work light mounted high on a wall.",
		systems = "Construction, power",
		kind = "Structure",
		sizeCells = cell,
		parts = {
			block("Frame", { 1.6, 0.9, 0.3 }, { 0, 5.8, 3.3 }),
			block(
				"Glow",
				{ 1.2, 0.55, 0.4 },
				{ 0, 5.8, 3 },
				{ name = "Lamp", light = { range = 18, brightness = 1.2 } }
			),
			block("Trim", { 1.8, 0.2, 0.9 }, { 0, 6.3, 2.98 }),
			block("Frame", { 0.12, 0.8, 0.12 }, { -0.35, 5.8, 2.76 }),
			block("Frame", { 0.12, 0.8, 0.12 }, { 0.35, 5.8, 2.76 }),
		},
	},
}

return recipes
