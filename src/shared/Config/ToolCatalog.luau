--!strict
-- Digging tools, in upgrade order.

export type Tool = {
	id: string,
	displayName: string,
	price: number,
	digPower: number, -- Hardness removed by one swing.
	cooldownSeconds: number,
}

local tools: { Tool } = {
	{
		id = "RustyShovel",
		displayName = "Rusty Shovel",
		price = 0,
		digPower = 1,
		cooldownSeconds = 0.4,
	},
	{
		id = "SteelShovel",
		displayName = "Steel Shovel",
		price = 150,
		digPower = 2,
		cooldownSeconds = 0.4,
	},
	{
		id = "Pickaxe",
		displayName = "Pickaxe",
		price = 900,
		digPower = 4,
		cooldownSeconds = 0.4,
	},
	{
		id = "PowerDrill",
		displayName = "Power Drill",
		price = 6000,
		digPower = 5,
		cooldownSeconds = 0.2,
	},
}

return tools
