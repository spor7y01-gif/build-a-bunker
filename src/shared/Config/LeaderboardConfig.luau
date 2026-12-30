--!strict
-- What players are ranked by. Each names a stat that ProgressService publishes on every Player, which is
-- all the ranking of this server needs. LeaderboardService keeps the ranking over all servers. An id names
-- a data store, so it is permanent once released.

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
	{ id = "Stars", displayName = "Best loved bunker", attribute = "Stat_stars", unit = "stars" },
	{ id = "Rescues", displayName = "Players helped up", attribute = "Stat_rescues", unit = "" },
}

return boards
