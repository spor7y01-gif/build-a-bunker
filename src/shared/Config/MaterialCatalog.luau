--!strict
-- Everything that can fill an underground cell.

export type Material = {
	id: string,
	displayName: string,
	colorHex: string,
	hardness: number, -- Digging power needed in total to break one cell.
	sellPrice: number,
	minLayer: number, -- First layer where it appears; 0 is just below the surface.
	-- "base" materials fill a layer. "ore" materials replace base cells at oreChance.
	kind: "base" | "ore",
	oreChance: number,
}

local materials: { Material } = {
	{
		id = "Dirt",
		displayName = "Dirt",
		colorHex = "#9C6B3F",
		hardness = 2,
		sellPrice = 1,
		minLayer = 0,
		kind = "base",
		oreChance = 0,
	},
	{
		id = "Clay",
		displayName = "Clay",
		colorHex = "#C9784E",
		hardness = 4,
		sellPrice = 3,
		minLayer = 4,
		kind = "base",
		oreChance = 0,
	},
	{
		id = "Stone",
		displayName = "Stone",
		colorHex = "#7F8A99",
		hardness = 8,
		sellPrice = 6,
		minLayer = 10,
		kind = "base",
		oreChance = 0,
	},
	{
		id = "Copper",
		displayName = "Copper Ore",
		colorHex = "#E08A4B",
		hardness = 6,
		sellPrice = 12,
		minLayer = 2,
		kind = "ore",
		oreChance = 0.08,
	},
	{
		id = "Iron",
		displayName = "Iron Ore",
		colorHex = "#D9C7B8",
		hardness = 12,
		sellPrice = 30,
		minLayer = 8,
		kind = "ore",
		oreChance = 0.06,
	},
	{
		id = "GlowCrystal",
		displayName = "Glow Crystal",
		colorHex = "#5CF2E3",
		hardness = 24,
		sellPrice = 120,
		minLayer = 18,
		kind = "ore",
		oreChance = 0.02,
	},
}

return materials
