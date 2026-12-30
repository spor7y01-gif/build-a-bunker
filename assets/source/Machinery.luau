--!strict
-- Machines. Moving pieces are in named groups, and a StatusLight shows whether the machine works.
local Kit = require("./Kit")
local block, wedge, ball, cylinder = Kit.block, Kit.wedge, Kit.ball, Kit.cylinder

local cell = { x = 1, y = 1, z = 1 }

local function mushroomFarm(): { Kit.Part }
	local parts = {
		block("Frame", { 15, 0.6, 14.6 }, { 0, 0.3, 0 }, { collide = true }),
		block("Status", { 1, 0.35, 0.15 }, { 0, 0.32, -7.32 }, { name = "StatusLight" }),
	}
	-- Two beds run front to back with a path between them.
	for side, x in { -4.6, 4.6 } do
		table.insert(parts, block("Body", { 5, 1.8, 13.4 }, { x, 1.5, 0 }, { collide = true }))
		table.insert(parts, block("Soil", { 4.4, 0.2, 12.8 }, { x, 2.4, 0 }))
		table.insert(parts, block("Frame", { 0.4, 5, 0.4 }, { x, 4.9, 6.4 }))
		table.insert(parts, block("Frame", { 0.4, 5, 0.4 }, { x, 4.9, -6.4 }))
		table.insert(parts, block("Frame", { 1, 0.4, 13.4 }, { x, 7.55, 0 }))
		local light = if side == 1 then { range = 14, brightness = 0.8 } else nil
		local lamp = { name = "Lamp", light = light }
		table.insert(parts, block("Glow", { 0.6, 0.2, 12 }, { x, 7.25, 0 }, lamp))
		for row, z in { -4.4, 0, 4.4 } do
			local height = if (row + side) % 2 == 0 then 1.7 else 1.1
			local offset = if row == 2 then 0.9 else -0.8
			local center = { x + offset, 2.5 + height / 2, z }
			table.insert(parts, cylinder("Stem", 0.7, height, "y", center))
			local top = { x + offset, 2.5 + height + 0.25, z }
			table.insert(parts, cylinder("Cap", height * 1.4, 0.7, "y", top))
		end
	end
	return parts
end

local recipes: { Kit.Recipe } = {
	{
		id = "HandCrankGenerator",
		category = "Power generation",
		description = "Starter generator with a copper coil and a big orange crank wheel.",
		systems = "Power",
		kind = "Structure",
		sizeCells = cell,
		motions = { CrankWheel = { kind = "Spin", axis = { 0, 0, 1 }, amount = 180 } },
		parts = {
			block("Frame", { 6, 0.6, 5 }, { 0, 0.3, 0 }, { collide = true }),
			block("Body", { 4.6, 2.6, 3 }, { 0, 1.9, 0.6 }, { collide = true }),
			cylinder("Metal", 2.4, 3.4, "x", { 0, 3.5, 0.6 }),
			cylinder("Trim", 2.7, 0.4, "x", { -1.2, 3.5, 0.6 }),
			cylinder("Trim", 2.7, 0.4, "x", { 1.2, 3.5, 0.6 }),
			block("Status", { 0.7, 0.35, 0.15 }, { 1.7, 2.8, -0.94 }, { name = "StatusLight" }),
			cylinder("Metal", 0.5, 1.1, "z", { 0, 2.6, -1.35 }, { group = "CrankWheel" }),
			cylinder("Frame", 3, 0.3, "z", { 0, 2.6, -1.5 }, { group = "CrankWheel" }),
			block("Trim", { 2.8, 0.35, 0.25 }, { 0, 2.6, -1.72 }, { group = "CrankWheel" }),
			cylinder("Rubber", 0.45, 0.9, "z", { 1.15, 2.6, -2.2 }, { group = "CrankWheel" }),
		},
	},
	{
		id = "BatteryBank",
		category = "Power generation",
		description = "Rack of four cells with charge lights.",
		systems = "Power storage (Phase 5)",
		kind = "Structure",
		sizeCells = cell,
		parts = {
			block("Frame", { 6.4, 0.6, 3.4 }, { 0, 0.3, 1.6 }, { collide = true }),
			block("Frame", { 6.4, 0.5, 3.4 }, { 0, 5.55, 1.6 }),
			block("Body", { 5.8, 4.7, 2.6 }, { 0, 2.95, 1.7 }, { collide = true }),
			cylinder("Trim", 1.1, 4, "y", { -2.1, 2.9, 0.4 }),
			cylinder("Trim", 1.1, 4, "y", { -0.7, 2.9, 0.4 }),
			cylinder("Trim", 1.1, 4, "y", { 0.7, 2.9, 0.4 }),
			cylinder("Trim", 1.1, 4, "y", { 2.1, 2.9, 0.4 }),
			block("Status", { 5, 0.25, 0.12 }, { 0, 5.55, -0.12 }, { name = "StatusLight" }),
			cylinder("Rubber", 0.4, 4.2, "x", { 0, 6, 1.6 }),
		},
	},
	{
		id = "VentFan",
		category = "Ventilation",
		description = "Box fan in a duct frame with four paddle blades.",
		systems = "Air",
		kind = "Structure",
		sizeCells = cell,
		motions = { FanBlade = { kind = "Spin", axis = { 0, 0, 1 }, amount = 420 } },
		parts = {
			block("Body", { 7, 0.9, 2.4 }, { 0, 0.45, 2.4 }, { collide = true }),
			block("Body", { 7, 0.9, 2.4 }, { 0, 6.95, 2.4 }, { collide = true }),
			block("Body", { 0.9, 5.6, 2.4 }, { -3.05, 3.7, 2.4 }, { collide = true }),
			block("Body", { 0.9, 5.6, 2.4 }, { 3.05, 3.7, 2.4 }, { collide = true }),
			block("Frame", { 5.2, 5.6, 0.2 }, { 0, 3.7, 3.4 }, { collide = true }),
			block("Trim", { 5.4, 0.22, 0.2 }, { 0, 3.7, 1.25 }),
			block("Trim", { 0.22, 5.8, 0.2 }, { 0, 3.7, 1.24 }),
			block("Status", { 0.7, 0.35, 0.15 }, { 2.6, 0.5, 1.16 }, { name = "StatusLight" }),
			cylinder("Trim", 1.2, 0.8, "z", { 0, 3.7, 2.3 }, { group = "FanBlade" }),
			block(
				"Metal",
				{ 4.7, 1, 0.16 },
				{ 0, 3.7, 2.3 },
				{ group = "FanBlade", rotation = { 0, 0, 45 } }
			),
			block(
				"Metal",
				{ 4.7, 1, 0.17 },
				{ 0, 3.7, 2.35 },
				{ group = "FanBlade", rotation = { 0, 0, -45 } }
			),
		},
	},
	{
		id = "WaterPurifier",
		category = "Water purification",
		description = "Dirty tank, filter column and clean tank joined by orange pipes.",
		systems = "Water, power",
		kind = "Structure",
		sizeCells = { x = 2, y = 1, z = 1 },
		motions = { PumpWheel = { kind = "Spin", axis = { 0, 0, 1 }, amount = 120 } },
		parts = {
			block("Frame", { 15, 0.6, 6.4 }, { 0, 0.3, 0 }, { collide = true }),
			cylinder("Body", 4.6, 5, "y", { -4.8, 3.1, 0.3 }, { collide = true }),
			cylinder("Frame", 4.9, 0.5, "y", { -4.8, 5.8, 0.3 }),
			cylinder("Glass", 4.4, 4.6, "y", { 4.8, 2.9, 0.3 }, { collide = true }),
			cylinder("Liquid", 4, 3.4, "y", { 4.8, 2.35, 0.3 }, { name = "WaterLevel" }),
			cylinder("Frame", 4.9, 0.5, "y", { 4.8, 5.4, 0.3 }),
			block("Body", { 3, 4.2, 3.2 }, { 0, 2.7, 0.5 }, { collide = true }),
			cylinder("Trim", 0.7, 9.6, "x", { 0, 6.4, 0.3 }),
			cylinder("Trim", 0.7, 1, "y", { -4.8, 6.3, 0.3 }),
			cylinder("Trim", 0.7, 1.2, "y", { 4.8, 6.2, 0.3 }),
			cylinder("Trim", 0.7, 2, "y", { 0, 5.6, 0.31 }),
			block("Status", { 0.8, 0.35, 0.15 }, { 0, 4.3, -1.15 }, { name = "StatusLight" }),
			cylinder("Frame", 0.5, 0.6, "z", { 0, 2.6, -1.3 }, { group = "PumpWheel" }),
			cylinder("Metal", 2, 0.25, "z", { 0, 2.6, -1.35 }, { group = "PumpWheel" }),
			block("Trim", { 1.7, 0.3, 0.2 }, { 0, 2.6, -1.52 }, { group = "PumpWheel" }),
		},
	},
	{
		id = "WaterTank",
		category = "Water purification",
		description = "Upright storage tank with a level window and a tap.",
		systems = "Water storage (Phase 5)",
		kind = "Structure",
		sizeCells = cell,
		parts = {
			cylinder("Frame", 6, 0.6, "y", { 0, 0.3, 0 }, { collide = true }),
			cylinder("Body", 5.4, 5.6, "y", { 0, 3.4, 0 }, { collide = true }),
			cylinder("Trim", 5.6, 0.4, "y", { 0, 2, 0 }),
			cylinder("Trim", 5.6, 0.4, "y", { 0, 5.2, 0 }),
			cylinder("Frame", 4.2, 0.7, "y", { 0, 6.5, 0 }),
			block("Frame", { 1.1, 2.6, 0.4 }, { 0, 3.6, -2.6 }),
			block("Liquid", { 0.7, 2.2, 0.2 }, { 0, 3.6, -2.75 }, { name = "WaterLevel" }),
			cylinder("Metal", 0.5, 0.8, "z", { 0, 1.3, -2.9 }),
		},
	},
	{
		id = "MushroomFarm",
		category = "Hydroponics",
		description = "Two raised beds of red-capped mushrooms under grow lamps.",
		systems = "Food, power, water",
		kind = "Structure",
		sizeCells = { x = 2, y = 1, z = 2 },
		parts = mushroomFarm(),
	},
	{
		id = "SpaceHeater",
		category = "Industrial machinery",
		description = "Floor heater with glowing bars behind a guard.",
		systems = "Heating (Phase 5), blizzard",
		kind = "Structure",
		sizeCells = cell,
		parts = {
			block("Frame", { 5, 0.5, 2.6 }, { 0, 0.25, 2.2 }, { collide = true }),
			block("Body", { 4.6, 3.6, 1.8 }, { 0, 2.3, 2.3 }, { collide = true }),
			wedge("Trim", { 4.6, 0.6, 1.8 }, { 0, 4.4, 2.3 }),
			block("Rubber", { 3.8, 2.4, 0.1 }, { 0, 2.3, 1.38 }),
			block("Heat", { 3.4, 0.25, 0.2 }, { 0, 1.6, 1.28 }, { name = "Lamp" }),
			block("Heat", { 3.4, 0.25, 0.2 }, { 0, 2.3, 1.28 }, { name = "Lamp" }),
			block("Heat", { 3.4, 0.25, 0.2 }, { 0, 3, 1.28 }, { name = "Lamp" }),
			block("Metal", { 0.15, 2.6, 0.15 }, { -1, 2.3, 1.1 }),
			block("Metal", { 0.15, 2.6, 0.15 }, { 1, 2.3, 1.1 }),
			block("Status", { 0.6, 0.25, 0.12 }, { 1.8, 3.8, 1.36 }, { name = "StatusLight" }),
		},
	},
	{
		id = "WarningSiren",
		category = "Industrial machinery",
		description = "Rotating red beacon and two horns on a post.",
		systems = "Disaster warnings (Phase 4)",
		kind = "Structure",
		sizeCells = cell,
		motions = { Beacon = { kind = "Spin", axis = { 0, 1, 0 }, amount = 240 } },
		parts = {
			cylinder("Frame", 2.4, 0.6, "y", { 0, 0.3, 0 }, { collide = true }),
			cylinder("Metal", 0.7, 5, "y", { 0, 3, 0 }, { collide = true }),
			block("Frame", { 1.4, 0.8, 1.4 }, { 0, 5.4, 0 }),
			cylinder("Trim", 1.1, 1.2, "x", { -1.2, 5.4, 0 }),
			cylinder("Trim", 1.7, 0.4, "x", { -1.95, 5.4, 0 }),
			cylinder("Trim", 1.1, 1.2, "x", { 1.2, 5.4, 0 }),
			cylinder("Trim", 1.7, 0.4, "x", { 1.95, 5.4, 0 }),
			cylinder("Alarm", 1, 1, "y", { 0, 6.3, 0 }, { group = "Beacon", name = "Lamp" }),
			block("Frame", { 0.9, 0.9, 0.2 }, { 0, 6.3, 0.5 }, { group = "Beacon" }),
			ball("Frame", 0.9, { 0, 6.9, 0 }),
		},
	},
	{
		id = "SumpPump",
		category = "Industrial machinery",
		description = "Squat pump with a spinning flywheel and a riser pipe.",
		systems = "Flash flood, power",
		kind = "Structure",
		sizeCells = cell,
		motions = { Flywheel = { kind = "Spin", axis = { 0, 0, 1 }, amount = 260 } },
		parts = {
			block("Frame", { 5.4, 0.6, 4.6 }, { 0, 0.3, 0.6 }, { collide = true }),
			cylinder("Body", 3, 3.2, "z", { -0.4, 2.1, 0.8 }, { collide = true }),
			cylinder("Trim", 3.3, 0.4, "z", { -0.4, 2.1, 2.1 }),
			cylinder("Metal", 1, 6.6, "y", { 1.9, 3.9, 1.6 }),
			cylinder("Trim", 1.4, 0.4, "y", { 1.9, 5.4, 1.6 }),
			cylinder("Metal", 0.9, 1.6, "x", { 1.1, 1.6, 1.6 }),
			block("Status", { 0.7, 0.3, 0.12 }, { 1.7, 0.75, -1.66 }, { name = "StatusLight" }),
			cylinder("Metal", 0.5, 0.8, "z", { -0.4, 2.1, -1 }, { group = "Flywheel" }),
			cylinder("Trim", 2.2, 0.3, "z", { -0.4, 2.1, -1.2 }, { group = "Flywheel" }),
			block("Frame", { 1.9, 0.3, 0.2 }, { -0.4, 2.1, -1.4 }, { group = "Flywheel" }),
		},
	},
	{
		id = "FuseBox",
		category = "Power generation",
		description = "Wall cabinet with four fuses and a big lever.",
		systems = "Thunderstorm, power",
		kind = "Structure",
		sizeCells = cell,
		parts = {
			block("Frame", { 3.4, 4.2, 0.5 }, { 0, 4.2, 3.74 }, { collide = true }),
			block("Body", { 3, 3.8, 0.6 }, { 0, 4.2, 3.4 }, { collide = true }),
			cylinder("Glass", 0.5, 1, "y", { -0.9, 4.9, 3 }),
			cylinder("Glass", 0.5, 1, "y", { -0.3, 4.9, 3 }),
			cylinder("Glass", 0.5, 1, "y", { 0.3, 4.9, 3 }),
			cylinder("Glass", 0.5, 1, "y", { 0.9, 4.9, 3 }),
			block("Trim", { 0.3, 1.1, 0.3 }, { 0, 3.4, 2.95 }),
			ball("Alarm", 0.5, { 0, 3.95, 2.9 }),
			block("Status", { 0.6, 0.25, 0.12 }, { 0.9, 2.7, 3.06 }, { name = "StatusLight" }),
			cylinder("Metal", 0.4, 1.6, "y", { 0.8, 7.1, 3.6 }),
		},
	},
}

return recipes
