--!strict
-- How far a machine can be upgraded. Saved like the materials in TierCatalog, by position in this list,
-- so only add to the end, and never past four entries.

export type MachineTier = {
	id: string, -- Also the variant in AssetStyles.
	displayName: string,
	durabilityFactor: number,
	-- Multiplies what the machine makes, stores or protects. What it uses stays the same.
	outputFactor: number,
	-- Upgrading to this tier costs the machine's price times this, plus the materials.
	priceFactor: number,
	materials: { [string]: number },
}

local tiers: { MachineTier } = {
	{
		id = "MarkOne",
		displayName = "Mk I",
		durabilityFactor = 1,
		outputFactor = 1,
		priceFactor = 0,
		materials = {},
	},
	{
		id = "MarkTwo",
		displayName = "Mk II",
		durabilityFactor = 1.5,
		outputFactor = 1.5,
		priceFactor = 1.5,
		materials = { Metal = 1 },
	},
	{
		id = "MarkThree",
		displayName = "Mk III",
		durabilityFactor = 2.25,
		outputFactor = 2.25,
		priceFactor = 3.5,
		materials = { Metal = 3 },
	},
}

return tiers
