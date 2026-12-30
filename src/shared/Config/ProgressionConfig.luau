--!strict
-- Experience, levels and rewards. Stats are counted by ProgressService:
--   cellsDug, deepestLayer (counted from 1), structuresPlaced, mostStructures (standing at once in the
--   player's own bunker), cashEarned (from selling what was dug), bunkerTier, toolsOwned, toolUpgrades,
--   secondsPlayed, disastersSurvived, disastersIntact (nothing broke), repairs (durability given back),
--   survived_<disaster id>

local DisasterCatalog = require("./DisasterCatalog")

export type Reward = { cash: number, xp: number, materials: { [string]: number } }
export type Goal = {
	id: string,
	displayName: string,
	description: string,
	stat: string,
	goal: number,
	reward: Reward,
}

-- Done in order. A step that is already met when it comes up is completed at once.
local tutorial: { Goal } = {
	{
		id = "FirstDig",
		displayName = "Dig 5 blocks",
		description = "Go down the stairs and dig at the yellow frame.",
		stat = "cellsDug",
		goal = 5,
		reward = { cash = 30, xp = 5, materials = { Wood = 3 } },
	},
	{
		id = "FirstSale",
		displayName = "Sell what you dug",
		description = "Use the Sell Box in your bunker.",
		stat = "cashEarned",
		goal = 1,
		reward = { cash = 20, xp = 5, materials = {} },
	},
	{
		id = "FirstBuild",
		displayName = "Build something",
		description = "Press Build, then pick a wall or a stool.",
		stat = "structuresPlaced",
		goal = 1,
		reward = { cash = 20, xp = 10, materials = {} },
	},
	{
		id = "FirstUpgrade",
		displayName = "Upgrade to a Shelter",
		description = "Open Menu, then Bunker.",
		stat = "bunkerTier",
		goal = 2,
		reward = { cash = 25, xp = 20, materials = { Scrap = 4 } },
	},
	{
		id = "FirstTool",
		displayName = "Get a second tool",
		description = "Visit the Tool Shop in the middle of the map.",
		stat = "toolsOwned",
		goal = 2,
		reward = { cash = 25, xp = 20, materials = { Wood = 4 } },
	},
	{
		id = "FirstDepth",
		displayName = "Dig down to layer 4",
		description = "Better finds start below your bunker.",
		stat = "deepestLayer",
		goal = 4,
		reward = { cash = 40, xp = 30, materials = { Supplies = 1 } },
	},
}

local achievements: { Goal } = {
	{
		id = "Digger1",
		displayName = "Getting Dirty",
		description = "Dig 100 blocks",
		stat = "cellsDug",
		goal = 100,
		reward = { cash = 75, xp = 40, materials = {} },
	},
	{
		id = "Digger2",
		displayName = "Human Mole",
		description = "Dig 1,000 blocks",
		stat = "cellsDug",
		goal = 1000,
		reward = { cash = 1000, xp = 400, materials = {} },
	},
	{
		id = "Depth1",
		displayName = "Clay Country",
		description = "Reach layer 5",
		stat = "deepestLayer",
		goal = 5,
		reward = { cash = 100, xp = 50, materials = {} },
	},
	{
		id = "Depth2",
		displayName = "Rock Bottom",
		description = "Reach layer 11",
		stat = "deepestLayer",
		goal = 11,
		reward = { cash = 500, xp = 200, materials = { Metal = 2 } },
	},
	{
		id = "Depth3",
		displayName = "It Glows Down Here",
		description = "Reach layer 19",
		stat = "deepestLayer",
		goal = 19,
		reward = { cash = 2000, xp = 600, materials = { Supplies = 3 } },
	},
	{
		id = "Builder1",
		displayName = "Homemaker",
		description = "Have 25 structures in your bunker",
		stat = "mostStructures",
		goal = 25,
		reward = { cash = 100, xp = 60, materials = { Wood = 5 } },
	},
	{
		id = "Builder2",
		displayName = "Architect",
		description = "Have 150 structures in your bunker",
		stat = "mostStructures",
		goal = 150,
		reward = { cash = 1000, xp = 400, materials = { Metal = 3 } },
	},
	{
		id = "Earner1",
		displayName = "Dirt Cheap",
		description = "Earn $1,000 from selling",
		stat = "cashEarned",
		goal = 1000,
		reward = { cash = 150, xp = 80, materials = {} },
	},
	{
		id = "Earner2",
		displayName = "Underground Economy",
		description = "Earn $25,000 from selling",
		stat = "cashEarned",
		goal = 25000,
		reward = { cash = 2500, xp = 600, materials = {} },
	},
	{
		id = "Bunker1",
		displayName = "Proper Bunker",
		description = "Upgrade your bunker to tier 3",
		stat = "bunkerTier",
		goal = 3,
		reward = { cash = 250, xp = 150, materials = {} },
	},
	{
		id = "Tools1",
		displayName = "Sharp Edge",
		description = "Upgrade your tools 4 times",
		stat = "toolUpgrades",
		goal = 4,
		reward = { cash = 150, xp = 100, materials = { Scrap = 5 } },
	},
	{
		id = "Survivor1",
		displayName = "Still Standing",
		description = "Survive a disaster",
		stat = "disastersSurvived",
		goal = 1,
		reward = { cash = 75, xp = 40, materials = { Scrap = 2 } },
	},
	{
		id = "Survivor2",
		displayName = "Seen Worse",
		description = "Survive 25 disasters",
		stat = "disastersSurvived",
		goal = 25,
		reward = { cash = 2000, xp = 600, materials = { Metal = 5 } },
	},
	{
		id = "Intact1",
		displayName = "Built to Last",
		description = "Get through 5 disasters with nothing broken",
		stat = "disastersIntact",
		goal = 5,
		reward = { cash = 500, xp = 250, materials = { Metal = 2 } },
	},
	{
		id = "Repairs1",
		displayName = "Good as New",
		description = "Repair 500 durability with a wrench",
		stat = "repairs",
		goal = 500,
		reward = { cash = 200, xp = 100, materials = { Scrap = 6 } },
	},
	{
		id = "Machines1",
		displayName = "Lights On",
		description = "Keep 5 machines running at once",
		stat = "mostRunning",
		goal = 5,
		reward = { cash = 150, xp = 80, materials = { Scrap = 5 } },
	},
	{
		id = "Machines2",
		displayName = "Power Station",
		description = "Keep 20 machines running at once",
		stat = "mostRunning",
		goal = 20,
		reward = { cash = 1500, xp = 400, materials = { Metal = 5 } },
	},
	{
		id = "Machines3",
		displayName = "Tuned Up",
		description = "Upgrade a machine to Mk III",
		stat = "bestMachine",
		goal = 3,
		reward = { cash = 500, xp = 200, materials = { Metal = 3 } },
	},
	{
		id = "Comfort1",
		displayName = "Home Comforts",
		description = "Spend 30 minutes in a bunker with water, food and good air",
		stat = "comfortMinutes",
		goal = 30,
		reward = { cash = 400, xp = 200, materials = { Supplies = 2 } },
	},
}

-- Each disaster brings its own.
for _, disaster in DisasterCatalog do
	table.insert(achievements, {
		id = `Survive{disaster.id}`,
		displayName = disaster.achievement.displayName,
		description = `Survive {disaster.achievement.survive} of: {disaster.displayName}`,
		stat = `survived_{disaster.id}`,
		goal = disaster.achievement.survive,
		reward = disaster.achievement.reward,
	})
end

-- One a day, in this order and then from the top again. Missing days changes nothing.
local dailyRewards: { Reward } = {
	{ cash = 50, xp = 10, materials = {} },
	{ cash = 60, xp = 10, materials = { Wood = 4 } },
	{ cash = 75, xp = 15, materials = { Scrap = 4 } },
	{ cash = 90, xp = 15, materials = { Stone = 4 } },
	{ cash = 110, xp = 20, materials = { Supplies = 1 } },
	{ cash = 130, xp = 20, materials = { Metal = 2 } },
	{ cash = 250, xp = 40, materials = { Supplies = 2, Metal = 2 } },
}

return table.freeze({
	tutorial = tutorial,
	achievements = achievements,
	dailyRewards = dailyRewards,

	maxLevel = 50,
	-- Going from level n to n + 1 takes xpBase * n ^ xpGrowth.
	xpBase = 30,
	xpGrowth = 1.4,
	-- For each point of hardness of a dug cell.
	xpPerHardness = 1,
	-- For each structure beyond the most a bunker has ever held, so rebuilding earns nothing.
	xpPerStructure = 4,
})
