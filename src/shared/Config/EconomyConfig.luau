--!strict
-- Where players trade and what the Resource Exchange can make. Prices of single materials are in
-- MaterialCatalog.

export type Recipe = {
	id: string,
	displayName: string,
	takes: { [string]: number },
	gives: { [string]: number },
}

local recipes: { Recipe } = {
	{
		id = "SmeltIron",
		displayName = "Smelt iron",
		takes = { Iron = 1 },
		gives = { Metal = 1 },
	},
	{
		id = "SmeltCopper",
		displayName = "Smelt copper",
		takes = { Copper = 3 },
		gives = { Metal = 1 },
	},
	{
		id = "MeltScrap",
		displayName = "Melt scrap",
		takes = { Scrap = 6 },
		gives = { Metal = 1 },
	},
}

return table.freeze({
	recipes = recipes,

	-- Share of the full price at the Sell Box in a player's own bunker, and at the hub's exchange.
	sellBoxRate = 0.8,
	exchangeRate = 1,

	-- From a character to the middle of a shop, exchange or sell box.
	stationReachStuds = 26,
	sellBoxReachStuds = 14,

	maxTradeCount = 999,
})
