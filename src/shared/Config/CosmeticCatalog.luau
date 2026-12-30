--!strict
-- Furniture collections. Each piece is a normal structure that copies the numbers of a plain one, so it is
-- placed, moved, sold and saved like any other and is never better. StructureCatalog and AssetCatalog add
-- the pieces to their lists. The id of a collection is also its variant in AssetStyles.

export type Piece = {
	id: string, -- Permanent, because saved bunkers store it.
	displayName: string,
	description: string,
	base: string, -- The structure in StructureCatalog whose numbers it copies.
	model: string?, -- Its own model. Without one it is the base's model in the collection's colors.
	price: number?, -- In cash. Without one it costs what the base costs.
	paintSlot: string?, -- For a model of its own.
}
export type Collection = {
	id: string,
	displayName: string,
	description: string,
	pieces: { Piece },
}

-- The pieces that every collection has.
local function basics(prefix: string, name: string): { Piece }
	return {
		{
			id = `{prefix}Wall`,
			displayName = `{name} Wall`,
			description = "As strong as any other wall. Upgrades keep its look.",
			base = "WallPanel",
		},
		{
			id = `{prefix}Floor`,
			displayName = `{name} Floor`,
			description = "A floor to match. Upgrades keep its look.",
			base = "FloorPanel",
		},
		{
			id = `{prefix}Table`,
			displayName = `{name} Table`,
			description = "The same sturdy table, dressed up.",
			base = "Table",
		},
		{
			id = `{prefix}Stool`,
			displayName = `{name} Stool`,
			description = "Goes with the table.",
			base = "Stool",
		},
		{
			id = `{prefix}Lamp`,
			displayName = `{name} Lamp`,
			description = "Light in the right mood.",
			base = "WallLamp",
		},
	}
end

local function with(prefix: string, name: string, own: { Piece }): { Piece }
	local pieces = basics(prefix, name)
	table.move(own, 1, #own, #pieces + 1, pieces)
	return pieces
end

local collections: { Collection } = {
	{
		id = "RetroAtomic",
		displayName = "Retro Atomic",
		description = "Mint, cherry and chrome from the year the bunker was a fashion.",
		pieces = with("Retro", "Retro", {
			{
				id = "RetroFridge",
				displayName = "Retro Fridge",
				description = "Rounded, humming and full of soda.",
				base = "Shelf",
				model = "RetroFridge",
				price = 45,
				paintSlot = "Body",
			},
			{
				id = "RetroRadio",
				displayName = "Console Radio",
				description = "Plays nothing but static and optimism.",
				base = "Table",
				model = "RetroRadio",
				price = 38,
				paintSlot = "Wood",
			},
		}),
	},
	{
		id = "Futuristic",
		displayName = "Futuristic",
		description = "White panels and light strips from a century that has not happened yet.",
		pieces = with("Futuristic", "Futuristic", {
			{
				id = "HoloTable",
				displayName = "Holo Table",
				description = "Shows a small world, slightly blue.",
				base = "Table",
				model = "HoloTable",
				price = 60,
			},
			{
				id = "SleepPod",
				displayName = "Sleep Pod",
				description = "Eight hours feel like nine.",
				base = "BunkBed",
				model = "SleepPod",
				price = 70,
				paintSlot = "Fabric",
			},
		}),
	},
	{
		id = "Military",
		displayName = "Military",
		description = "Olive drab, brass and everything in its place.",
		pieces = with("Military", "Military", {
			{
				id = "MapTable",
				displayName = "Map Table",
				description = "Push the little flags around until you feel ready.",
				base = "Table",
				model = "MapTable",
				price = 48,
			},
			{
				id = "FieldLocker",
				displayName = "Field Locker",
				description = "Three doors, and none of them is yours.",
				base = "Shelf",
				model = "FieldLocker",
				price = 40,
				paintSlot = "Body",
			},
		}),
	},
	{
		id = "LuxuryBillionaire",
		displayName = "Luxury Billionaire",
		description = "Marble, velvet and gold, a long way below the taxman.",
		pieces = with("Luxury", "Luxury", {
			{
				id = "GrandPiano",
				displayName = "Grand Piano",
				description = "Nobody asks how it got down the ladder.",
				base = "Table",
				model = "GrandPiano",
				price = 120,
				paintSlot = "Body",
			},
			{
				id = "VelvetSofa",
				displayName = "Velvet Sofa",
				description = "Deep enough to lose a tycoon in.",
				base = "Stool",
				model = "VelvetSofa",
				price = 85,
				paintSlot = "Fabric",
			},
		}),
	},
	{
		id = "CozyShelter",
		displayName = "Cozy Shelter",
		description = "Warm wood, wool and a good book for the length of the storm.",
		pieces = with("Cozy", "Cozy", {
			{
				id = "Armchair",
				displayName = "Armchair",
				description = "With the dent already in it.",
				base = "Stool",
				model = "Armchair",
				price = 36,
				paintSlot = "Fabric",
			},
			{
				id = "Bookcase",
				displayName = "Bookcase",
				description = "Mostly crime novels, and one manual on ventilation.",
				base = "Shelf",
				model = "Bookcase",
				price = 42,
				paintSlot = "Wood",
			},
		}),
	},
	{
		id = "Steampunk",
		displayName = "Steampunk",
		description = "Brass, leather and more valves than anyone needs.",
		pieces = with("Steampunk", "Steampunk", {
			{
				id = "BrassBoiler",
				displayName = "Brass Boiler",
				description = "Gurgles importantly. It powers nothing.",
				base = "Shelf",
				model = "BrassBoiler",
				price = 65,
			},
			{
				id = "GearClock",
				displayName = "Gear Clock",
				description = "Hangs on a wall. Right twice a day, and proud of it.",
				base = "WallLamp",
				model = "GearClock",
				price = 40,
			},
		}),
	},
}

return collections
