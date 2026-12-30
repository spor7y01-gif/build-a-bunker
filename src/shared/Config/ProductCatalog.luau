--!strict
-- Optional Robux purchases. Prices are not stored here: they are set on the Creator Dashboard and
-- the shop reads them live, because Roblox can show different players different prices.

export type Product = {
	key: string,
	displayName: string,
	kind: "GamePass" | "DeveloperProduct",
	-- 0 means the item does not exist on the Creator Dashboard yet, so it must not be offered.
	robloxId: number,
	disclosure: string, -- Shown beside the buy button, and states exactly what the player gets.
}

local products: { Product } = {
	{
		key = "Vip",
		displayName = "VIP",
		kind = "GamePass",
		robloxId = 0,
		disclosure = "Permanent. VIP name tag, gold hard hat and the VIP furniture set.",
	},
	{
		key = "BunkerSlot",
		displayName = "Extra Bunker Slot",
		kind = "GamePass",
		robloxId = 0,
		disclosure = "Permanent. Adds one more bunker save.",
	},
	{
		key = "BlueprintKit",
		displayName = "Blueprint Kit",
		kind = "GamePass",
		robloxId = 0,
		disclosure = "Permanent. Copy and paste rooms. You still pay cash for every structure.",
	},
	{
		key = "NeonToolSkins",
		displayName = "Neon Tool Skins",
		kind = "GamePass",
		robloxId = 0,
		disclosure = "Permanent. Changes how your tools look, not how they dig.",
	},
	{
		key = "SellBoost30",
		displayName = "30-Minute Sell Boost",
		kind = "DeveloperProduct",
		robloxId = 0,
		disclosure = "Sell for 25% more cash for 30 minutes of play time. The timer stops offline.",
	},
}

return products
