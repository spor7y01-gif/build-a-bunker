--!strict
-- Every tool. Digging tools are in upgrade order.

export type Tool = {
	id: string,
	displayName: string,
	description: string,
	kind: "Dig" | "Repair",
	rarity: "Common" | "Uncommon" | "Rare" | "Epic",
	price: number,
	materials: { [string]: number },
	unlockLevel: number, -- The player's level.
	-- Hardness removed, or durability repaired, by one swing at upgrade level 1.
	power: number,
	cooldownSeconds: number,
	-- Cash for the first upgrade. ToolUpgradeConfig decides the rest.
	upgradePrice: number,
	-- False keeps it out of the shop.
	forSale: boolean,
}

local tools: { Tool } = {
	{
		id = "RustyShovel",
		displayName = "Rusty Shovel",
		description = "It was in the shed. It still digs.",
		kind = "Dig",
		rarity = "Common",
		price = 0,
		materials = {},
		unlockLevel = 1,
		power = 1,
		cooldownSeconds = 0.4,
		upgradePrice = 40,
		forSale = true,
	},
	{
		id = "SteelShovel",
		displayName = "Steel Shovel",
		description = "Goes through dirt in one swing.",
		kind = "Dig",
		rarity = "Common",
		price = 150,
		materials = {},
		unlockLevel = 2,
		power = 2,
		cooldownSeconds = 0.4,
		upgradePrice = 120,
		forSale = true,
	},
	{
		id = "Pickaxe",
		displayName = "Pickaxe",
		description = "Made for clay, stone and ore.",
		kind = "Dig",
		rarity = "Uncommon",
		price = 900,
		materials = { Wood = 4, Metal = 2 },
		unlockLevel = 5,
		power = 4,
		cooldownSeconds = 0.4,
		upgradePrice = 500,
		forSale = true,
	},
	{
		id = "PowerDrill",
		displayName = "Power Drill",
		description = "Twice as many hits as anything else.",
		kind = "Dig",
		rarity = "Rare",
		price = 6000,
		materials = { Metal = 12, Supplies = 3 },
		unlockLevel = 12,
		power = 5,
		cooldownSeconds = 0.2,
		upgradePrice = 2500,
		forSale = true,
	},
	{
		id = "RepairWrench",
		displayName = "Repair Wrench",
		description = "Fixes damaged structures.",
		kind = "Repair",
		rarity = "Uncommon",
		price = 120,
		materials = { Scrap = 4 },
		unlockLevel = 2,
		power = 25,
		cooldownSeconds = 0.5,
		upgradePrice = 100,
		forSale = true,
	},
}

return tools
