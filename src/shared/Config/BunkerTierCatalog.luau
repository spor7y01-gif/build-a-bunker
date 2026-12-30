--!strict
-- The stages a bunker grows through, in order. A saved bunker stores its position in this list, so
-- only add to the end.

export type BunkerTier = {
	id: string,
	displayName: string,
	-- What it takes to upgrade to this tier. Materials must fit in the storage of the tier before.
	cash: number,
	materials: { [string]: number },
	playerLevel: number,
	layer: number, -- Layers that must have been dug, counted from 1.
	-- What it gives.
	backpackCapacity: number,
	storagePerResource: number, -- Before storage crates, which add to it.
	maxStructures: number, -- Never above BuildConfig.maxStructures.
}

local tiers: { BunkerTier } = {
	{
		id = "Dugout",
		displayName = "Dugout",
		cash = 0,
		materials = {},
		playerLevel = 1,
		layer = 1,
		backpackCapacity = 20,
		storagePerResource = 10,
		maxStructures = 80,
	},
	{
		id = "Shelter",
		displayName = "Shelter",
		cash = 100,
		materials = { Wood = 3 },
		playerLevel = 1,
		layer = 1,
		backpackCapacity = 30,
		storagePerResource = 20,
		maxStructures = 160,
	},
	{
		id = "Bunker",
		displayName = "Bunker",
		cash = 800,
		materials = { Wood = 15, Stone = 10, Metal = 3 },
		playerLevel = 5,
		layer = 5,
		backpackCapacity = 45,
		storagePerResource = 40,
		maxStructures = 300,
	},
	{
		id = "Stronghold",
		displayName = "Stronghold",
		cash = 5000,
		materials = { Stone = 30, Metal = 15, Supplies = 5 },
		playerLevel = 12,
		layer = 11,
		backpackCapacity = 60,
		storagePerResource = 70,
		maxStructures = 450,
	},
	{
		id = "UndergroundCity",
		displayName = "Underground City",
		cash = 25000,
		materials = { Stone = 60, Metal = 40, Supplies = 15 },
		playerLevel = 22,
		layer = 19,
		backpackCapacity = 80,
		storagePerResource = 120,
		maxStructures = 600,
	},
}

return tiers
