--!strict
-- What players are ranked by. Each names a stat that ProgressService publishes on every Player, so the
-- ranking of this server needs nothing more. Rankings over all servers come with Phase 8.

export type Board = {
	id: string,
	displayName: string,
	attribute: string,
	unit: string, -- After the number. Empty for none.
}

local boards: { Board } = {
	{ id = "Depth", displayName = "Deepest layer", attribute = "Stat_deepestLayer", unit = "" },
	{
		id = "Survived",
		displayName = "Disasters survived",
		attribute = "Stat_disastersSurvived",
		unit = "",
	},
	{
		id = "Structures",
		displayName = "Largest bunker",
		attribute = "Stat_mostStructures",
		unit = "structures",
	},
	{ id = "Earned", displayName = "Cash earned", attribute = "Stat_cashEarned", unit = "$" },
	{ id = "Experience", displayName = "Experience", attribute = "Xp", unit = "XP" },
}

return boards
