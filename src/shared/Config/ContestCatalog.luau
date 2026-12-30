--!strict
-- Contests that players start and join when they feel like it. Each counts a stat for a while and ranks
-- everyone who joined. Alone, a player runs against their own best.

local ProgressionConfig = require("./ProgressionConfig")

export type Contest = {
	id: string, -- Permanent, because the best score is saved as best_<id>.
	displayName: string,
	description: string,
	unit: string,
	stat: string,
	seconds: number,
	-- For everyone who scores at least `least`.
	least: number,
	reward: ProgressionConfig.Reward,
	-- On top, for the first place among two or more who scored.
	winnerReward: ProgressionConfig.Reward,
}

local contests: { Contest } = {
	{
		id = "DigRace",
		displayName = "Dig Race",
		description = "Dig the most blocks in 2 minutes.",
		unit = "blocks",
		stat = "cellsDug",
		seconds = 120,
		least = 10,
		reward = { cash = 40, xp = 20, materials = {} },
		winnerReward = { cash = 60, xp = 30, materials = { Scrap = 2 } },
	},
	{
		id = "OreRush",
		displayName = "Ore Rush",
		description = "Dig up the most ore in 4 minutes.",
		unit = "ore",
		stat = "oreDug",
		seconds = 240,
		least = 3,
		reward = { cash = 60, xp = 30, materials = {} },
		winnerReward = { cash = 90, xp = 45, materials = { Metal = 1 } },
	},
}

return table.freeze({
	contests = contests,
	joinSeconds = 20,
	-- Before the next one can start on this server.
	restSeconds = 120,

	-- The hard mode for disasters: everything hits this much harder, and pays that much more.
	hardFactor = 1.5,

	-- The practice drill.
	drillWarningSeconds = 30,
	drillHoldSeconds = 12,
})
