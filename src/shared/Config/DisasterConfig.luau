--!strict
-- What all disasters have in common. Single disasters are in DisasterCatalog, and the time between
-- them is in GameConfig.

-- How much of a hit reaches a structure, by the kind of damage and the structure's category. What is
-- left out takes none. Better building materials help through their durability.
local vulnerability: { [string]: { [string]: number } } = {
	Electric = { Power = 1, Air = 1, Water = 1, Heat = 1, Food = 0.6 },
	Water = { Furniture = 1, Power = 1.5, Heat = 1.5, Food = 1, Storage = 0.6, Structure = 0.3 },
	Quake = {
		Structure = 1,
		Furniture = 0.5,
		Storage = 0.6,
		Power = 1,
		Air = 1,
		Water = 1.2,
		Heat = 1,
		Food = 1,
	},
	Cold = { Water = 1.5, Food = 1.5, Air = 0.8, Power = 0.6 },
	Impact = {
		Structure = 1,
		Furniture = 0.8,
		Storage = 0.8,
		Power = 1,
		Air = 1,
		Water = 1,
		Heat = 1,
		Food = 1,
	},
}

return table.freeze({
	vulnerability = vulnerability,

	-- How often the server works out where everyone is and what happens to them.
	stepSeconds = 0.25,

	-- Difficulty multiplies damage, water and cold, and also the reward. 1 is normal. It comes from the
	-- bunker's tier and its owner's level, so beginners and experts share one disaster fairly.
	difficultyByTier = table.freeze({ 0.5, 0.75, 1, 1.35, 1.7 }),
	difficultyPerLevel = 0.01,
	maxDifficulty = 2.2,

	-- Below this share of its durability a structure stops working until it is repaired.
	brokenBelow = 0.35,
	-- Repairing everything from the menu costs this share of what the damaged part cost to build. The
	-- Repair Wrench does it for free.
	repairPriceShare = 0.4,

	-- Shares of the reward.
	knockedOutShare = 0.25,
	shelterBonusShare = 0.25,
	intactBonusShare = 0.25,
	-- Someone who spent this share of the disaster underground counts as sheltered.
	shelteredFrom = 0.6,

	-- Fallen rock that waits to be cleared.
	maxRubblePerPlot = 8,
	rubbleReachStuds = 14,
	rubbleMaterialId = "Stone",

	-- Heaters warm this many cells around them.
	heatReachCells = 3,
	mostHeaters = 2,
})
