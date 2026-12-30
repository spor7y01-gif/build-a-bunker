--!strict
-- Daily and weekly quests. Each counts a stat from the moment it is handed out, and pays by itself when it
-- is done. Everyone gets the same ones on the same day, so that friends can do them together. A quest that
-- is not finished is simply replaced, and missing a day costs nothing.

local ProgressionConfig = require("./ProgressionConfig")

export type Reward = ProgressionConfig.Reward
export type Quest = {
	id: string, -- Permanent, because saves hold it.
	displayName: string,
	description: string,
	-- No two quests that are handed out together are of one kind.
	kind: string,
	stat: string,
	goal: number,
	reward: Reward, -- For a bunker of the first tier. See `rewardByTier`.
	needsOthers: boolean?, -- Cannot be done alone. At most one of these is handed out at a time.
}

local daily: { Quest } = {
	{
		id = "DigShort",
		displayName = "Stretch Your Arms",
		description = "Dig 30 blocks",
		kind = "Dig",
		stat = "cellsDug",
		goal = 30,
		reward = { cash = 60, xp = 25, materials = {} },
	},
	{
		id = "DigLong",
		displayName = "Move the Earth",
		description = "Dig 80 blocks",
		kind = "Dig",
		stat = "cellsDug",
		goal = 80,
		reward = { cash = 110, xp = 45, materials = { Wood = 2 } },
	},
	{
		id = "OreDaily",
		displayName = "Shiny Things",
		description = "Dig up 8 pieces of ore",
		kind = "Ore",
		stat = "oreDug",
		goal = 8,
		reward = { cash = 90, xp = 35, materials = {} },
	},
	{
		id = "SellDaily",
		displayName = "Market Day",
		description = "Earn $150 from what you dig",
		kind = "Sell",
		stat = "cashEarned",
		goal = 150,
		reward = { cash = 70, xp = 30, materials = { Scrap = 2 } },
	},
	{
		id = "BuildDaily",
		displayName = "Handy Work",
		description = "Place 8 structures",
		kind = "Build",
		stat = "structuresPlaced",
		goal = 8,
		reward = { cash = 60, xp = 30, materials = { Wood = 3 } },
	},
	{
		id = "SmeltDaily",
		displayName = "Warm by the Furnace",
		description = "Smelt 3 times at the Resource Exchange",
		kind = "Smelt",
		stat = "smelted",
		goal = 3,
		reward = { cash = 80, xp = 30, materials = {} },
	},
	{
		id = "SurviveDaily",
		displayName = "Weather It",
		description = "Survive a disaster",
		kind = "Survive",
		stat = "disastersSurvived",
		goal = 1,
		reward = { cash = 100, xp = 40, materials = { Scrap = 2 } },
	},
	{
		id = "SurviveTwice",
		displayName = "Twice Lucky",
		description = "Survive 2 disasters",
		kind = "Survive",
		stat = "disastersSurvived",
		goal = 2,
		reward = { cash = 160, xp = 60, materials = { Supplies = 1 } },
	},
	{
		id = "ContestDaily",
		displayName = "Good Sport",
		description = "Finish a contest, alone or against others",
		kind = "Contest",
		stat = "contestsFinished",
		goal = 1,
		reward = { cash = 80, xp = 35, materials = {} },
	},
}

local weekly: { Quest } = {
	{
		id = "DigWeek",
		displayName = "Tunnel Vision",
		description = "Dig 400 blocks",
		kind = "Dig",
		stat = "cellsDug",
		goal = 400,
		reward = { cash = 500, xp = 200, materials = { Metal = 2 } },
	},
	{
		id = "SellWeek",
		displayName = "Going Concern",
		description = "Earn $1,200 from what you dig",
		kind = "Sell",
		stat = "cashEarned",
		goal = 1200,
		reward = { cash = 450, xp = 180, materials = { Scrap = 6 } },
	},
	{
		id = "SurviveWeek",
		displayName = "Seven Lives",
		description = "Survive 6 disasters",
		kind = "Survive",
		stat = "disastersSurvived",
		goal = 6,
		reward = { cash = 600, xp = 240, materials = { Supplies = 2 } },
	},
	{
		id = "BuildWeek",
		displayName = "Room for More",
		description = "Place 50 structures",
		kind = "Build",
		stat = "structuresPlaced",
		goal = 50,
		reward = { cash = 400, xp = 180, materials = { Wood = 8 } },
	},
	{
		id = "OreWeek",
		displayName = "Vein Hunter",
		description = "Dig up 60 pieces of ore",
		kind = "Ore",
		stat = "oreDug",
		goal = 60,
		reward = { cash = 550, xp = 220, materials = { Metal = 2 } },
	},
	{
		id = "TogetherWeek",
		displayName = "Full House",
		description = "Survive 3 disasters in a bunker with someone else",
		kind = "Together",
		stat = "coopSurvivals",
		goal = 3,
		reward = { cash = 500, xp = 200, materials = { Supplies = 2 } },
		needsOthers = true,
	},
	{
		id = "VisitWeek",
		displayName = "Good Neighbor",
		description = "Visit the bunkers of 3 other players",
		kind = "Visit",
		stat = "bunkersVisited",
		goal = 3,
		reward = { cash = 300, xp = 150, materials = { Wood = 5 } },
		needsOthers = true,
	},
}

return table.freeze({
	daily = daily,
	weekly = weekly,

	dailyCount = 3,
	weeklyCount = 3,
	-- Bought quests stay until they are done. No more can be bought while this many are open.
	mostExtraOpen = 3,

	-- Rewards grow with the best bunker the player has, so quests stay worth doing.
	rewardByTier = table.freeze({ 1, 1.5, 2.25, 3.25, 4.5 }),
})
