--!strict
-- What structural pieces can be made of, weakest first. A saved bunker stores the position in this
-- list, so only add to the end, and never past four entries without a new layout format.

export type Tier = {
	id: string, -- Also the variant in AssetStyles.
	displayName: string,
	-- Multiplies the structure's own durability.
	durabilityFactor: number,
	-- Upgrading to this tier costs the structure's price times this, plus the materials.
	priceFactor: number,
	materials: { [string]: number },
}

local tiers: { Tier } = {
	{
		id = "Timber",
		displayName = "Timber",
		durabilityFactor = 1,
		priceFactor = 0,
		materials = {},
	},
	{
		id = "Concrete",
		displayName = "Concrete",
		durabilityFactor = 2.5,
		priceFactor = 2,
		materials = { Stone = 2 },
	},
	{
		id = "Steel",
		displayName = "Steel",
		durabilityFactor = 5,
		priceFactor = 5,
		materials = { Metal = 1 },
	},
}

return tiers
