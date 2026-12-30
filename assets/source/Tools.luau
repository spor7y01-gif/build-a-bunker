--!strict
-- Handheld tools. The origin is where the hand holds the tool, and the first part is the Handle.
-- With the default grip a held tool points up along +Y and faces forward along -Z.
local Kit = require("./Kit")
local block, wedge, cylinder = Kit.block, Kit.wedge, Kit.cylinder

local recipes: { Kit.Recipe } = {
	{
		id = "Shovel",
		category = "Excavation equipment",
		description = "Pointed digging shovel with a D-shaped handle.",
		systems = "Tools, digging",
		kind = "Tool",
		variants = { "RustyTool", "SteelTool" },
		parts = {
			cylinder("ToolGrip", 0.28, 3.4, "y", { 0, 0.5, 0 }, { name = "Handle" }),
			block("ToolGrip", { 0.9, 0.24, 0.24 }, { 0, -1.75, 0 }),
			block(
				"ToolGrip",
				{ 0.2, 0.7, 0.22 },
				{ -0.27, -1.42, 0 },
				{ rotation = { 0, 0, -30 } }
			),
			block("ToolGrip", { 0.2, 0.7, 0.22 }, { 0.27, -1.42, 0 }, { rotation = { 0, 0, 30 } }),
			cylinder("ToolHead", 0.4, 0.7, "y", { 0, 2.3, 0 }),
			block("ToolHead", { 1.3, 1.1, 0.16 }, { 0, 3.05, 0 }),
			-- Two wedges meet in the middle to make the point.
			wedge(
				"ToolHead",
				{ 0.16, 0.65, 0.65 },
				{ -0.325, 3.92, 0 },
				{ rotation = { 0, 90, 0 } }
			),
			wedge(
				"ToolHead",
				{ 0.16, 0.65, 0.65 },
				{ 0.325, 3.92, 0 },
				{ rotation = { 0, -90, 0 } }
			),
		},
	},
	{
		id = "Pickaxe",
		category = "Excavation equipment",
		description = "Two-ended pickaxe for hard rock.",
		systems = "Tools, digging",
		kind = "Tool",
		parts = {
			cylinder("Wood", 0.3, 4.2, "y", { 0, 0.9, 0 }, { name = "Handle" }),
			cylinder("Trim", 0.38, 0.9, "y", { 0, -0.6, 0 }),
			block("Frame", { 0.55, 0.65, 0.8 }, { 0, 2.8, 0 }),
			block("Metal", { 0.36, 0.42, 1 }, { 0, 2.76, -0.8 }, { rotation = { -14, 0, 0 } }),
			block("Metal", { 0.36, 0.42, 1 }, { 0, 2.76, 0.8 }, { rotation = { 14, 0, 0 } }),
			wedge("Metal", { 0.32, 0.4, 1 }, { 0, 2.42, -1.68 }, { rotation = { -28, 0, 0 } }),
			wedge("Metal", { 0.32, 0.4, 1 }, { 0, 2.42, 1.68 }, { rotation = { 28, 180, 0 } }),
		},
	},
	{
		id = "PowerDrill",
		category = "Excavation equipment",
		description = "Two-handed drill with a stepped bit and a clip-on battery.",
		systems = "Tools, digging",
		kind = "Tool",
		motions = { DrillBit = { kind = "Spin", axis = { 0, 0, 1 }, amount = 1440 } },
		parts = {
			block("Rubber", { 0.42, 1.2, 0.5 }, { 0, 0, 0 }, { name = "Handle" }),
			block("Trim", { 0.9, 0.95, 2 }, { 0, 0.95, -0.4 }),
			block("Frame", { 1, 0.5, 0.3 }, { 0, 0.95, 0.6 }),
			block("Frame", { 0.8, 0.5, 1 }, { 0, -0.8, 0 }),
			block("Status", { 0.3, 0.14, 0.06 }, { 0, -0.75, 0.52 }, { name = "StatusLight" }),
			cylinder("Rubber", 0.3, 1, "x", { -0.85, 0.95, -1 }),
			cylinder("Frame", 0.8, 0.5, "z", { 0, 0.95, -1.6 }),
			cylinder("Metal", 0.6, 0.7, "z", { 0, 0.95, -2.15 }, { group = "DrillBit" }),
			block("Metal", { 0.44, 0.44, 0.7 }, { 0, 0.95, -2.8 }, { group = "DrillBit" }),
			block(
				"Metal",
				{ 0.28, 0.28, 0.7 },
				{ 0, 0.95, -3.4 },
				{ group = "DrillBit", rotation = { 0, 0, 45 } }
			),
		},
	},
	{
		id = "RepairWrench",
		category = "Excavation equipment",
		description = "Oversized open-ended wrench for repairs.",
		systems = "Tools, repairs",
		kind = "Tool",
		parts = {
			block("Trim", { 0.4, 1.8, 0.3 }, { 0, 0, 0 }, { name = "Handle" }),
			block("Metal", { 0.5, 1.2, 0.26 }, { 0, 1.4, 0 }),
			block("Metal", { 1.1, 0.5, 0.32 }, { 0, 2.1, 0 }),
			block("Metal", { 0.36, 0.75, 0.32 }, { -0.45, 2.65, 0 }, { rotation = { 0, 0, 12 } }),
			block("Metal", { 0.36, 0.75, 0.32 }, { 0.45, 2.65, 0 }, { rotation = { 0, 0, -12 } }),
			cylinder("Metal", 0.6, 0.34, "z", { 0, -1, 0 }),
		},
	},
}

return recipes
