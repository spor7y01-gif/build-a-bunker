--!strict
-- Everything that can be bought with Robux: what it is called, what it gives and its Roblox id. This is the
-- only place for ids. docs/MONETIZATION_SETUP.md says how to get them.
--
-- Prices are not here. They are set on the Creator Dashboard and read live, because Roblox can show
-- different players different prices.

export type PictureRef = { kind: "Structure" | "Tool" | "Material" | "Look" | "Icon", id: string }

-- What a game pass gives for as long as it is owned. Looked up live and never saved, because Roblox lets
-- players try a pass for a while. Entitlements adds up what all passes of a player give.
export type Grants = {
	collections: { string }?, -- Ids in CosmeticCatalog.
	looks: { string }?, -- Ids in LookCatalog.
	bunkerSlots: number?, -- More saved bunkers.
	blueprints: number?, -- How many rooms can be saved and built again.
	undoSteps: number?, -- Added to BuildConfig.undoSteps.
	undoSeconds: number?, -- Added to BuildConfig.undoSeconds.
	paints: boolean?, -- The extra colors in PaintCatalog.
}

-- What a developer product gives, once for each purchase. PurchaseService has a handler for each kind.
export type Reward = {
	kind: "Cash"
		| "Materials"
		| "DigBoost"
		| "ResourceBoost"
		| "ServerBoost"
		| "RepairKit"
		| "Quests",
	amount: number, -- Cash, seconds or pieces. Unused for Materials.
	materials: { [string]: number }?,
}

export type Offer = {
	key: string, -- Permanent, because it names the pass in code and in messages.
	kind: "GamePass" | "DeveloperProduct",
	-- 0 means that it does not exist on the Creator Dashboard yet, so it is never offered.
	robloxId: number,
	displayName: string,
	description: string,
	category: "Passes" | "Supplies" | "Boosts" | "Services",
	benefits: { string }, -- Exactly what the player gets, one line each.
	fine: string, -- What they should know before they buy.
	pictures: { PictureRef }, -- The first one stands on its card.
	grants: Grants?, -- Game passes only.
	reward: Reward?, -- Developer products only.
	-- Set while the game cannot deliver it yet. It then stays off sale even with an id.
	comingSoon: string?,
}

local PERMANENT = "Yours for good. Works in every bunker you own."
local PLAY_TIME = "The time only runs while you play, and buying more adds to it."

local offers: { Offer } = {
	-- Game passes
	{
		key = "Vip",
		kind = "GamePass",
		robloxId = 0,
		displayName = "VIP",
		description = "Look the part, and furnish your bunker like it is 1955.",
		category = "Passes",
		benefits = {
			"VIP tag over your head",
			"Gold hard hat",
			"Retro Atomic collection: 7 pieces to build",
		},
		fine = `{PERMANENT} Looks only. Pieces cost the same cash as plain ones.`,
		pictures = {
			{ kind = "Look", id = "GoldHardHat" },
			{ kind = "Structure", id = "RetroFridge" },
			{ kind = "Structure", id = "RetroRadio" },
		},
		grants = { collections = { "RetroAtomic" }, looks = { "VipTag", "GoldHardHat" } },
	},
	{
		key = "AdvancedBuilder",
		kind = "GamePass",
		robloxId = 0,
		displayName = "Advanced Builder",
		description = "More room for second thoughts, and more colors to have them in.",
		category = "Passes",
		benefits = {
			"Undo your last 80 building steps instead of 20",
			"Undo for 15 minutes instead of 3",
			"6 extra paint colors",
			"Military collection: 7 pieces to build",
		},
		fine = PERMANENT,
		pictures = {
			{ kind = "Structure", id = "MapTable" },
			{ kind = "Structure", id = "FieldLocker" },
			{ kind = "Structure", id = "MilitaryWall" },
		},
		grants = {
			collections = { "Military" },
			undoSteps = 60,
			undoSeconds = 720,
			paints = true,
		},
	},
	{
		key = "GoldenTools",
		kind = "GamePass",
		robloxId = 0,
		displayName = "Golden Tool Collection",
		description = "Every tool you own, in gold.",
		category = "Passes",
		benefits = {
			"Golden look for every shovel, pickaxe, drill and wrench",
			"Switch it on or off at any time",
		},
		fine = `{PERMANENT} Looks only. Golden tools dig exactly like plain ones, and you still have to get each tool in the game.`,
		pictures = {
			{ kind = "Look", id = "GoldenTools" },
		},
		grants = { looks = { "GoldenTools" } },
	},
	{
		key = "LuxuryLiving",
		kind = "GamePass",
		robloxId = 0,
		displayName = "Luxury Living",
		description = "Marble and velvet, or blankets and books. Both are included.",
		category = "Passes",
		benefits = {
			"Luxury Billionaire collection: 7 pieces to build",
			"Cozy Shelter collection: 7 pieces to build",
		},
		fine = `{PERMANENT} Looks only. Pieces cost the same cash as plain ones.`,
		pictures = {
			{ kind = "Structure", id = "GrandPiano" },
			{ kind = "Structure", id = "VelvetSofa" },
			{ kind = "Structure", id = "Armchair" },
			{ kind = "Structure", id = "Bookcase" },
		},
		grants = { collections = { "LuxuryBillionaire", "CozyShelter" } },
	},
	{
		key = "BunkerSlot",
		kind = "GamePass",
		robloxId = 0,
		displayName = "Additional Bunker Save Slot",
		description = "A second plot of untouched rock, saved beside your first bunker.",
		category = "Passes",
		benefits = {
			"One more saved bunker, so two in all",
			"Switch between them from the title screen or the Bunker page",
		},
		fine = `{PERMANENT} Your cash, level, tools and materials are shared. The new bunker starts at the first tier.`,
		pictures = { { kind = "Icon", id = "Bunker" } },
		grants = { bunkerSlots = 1 },
	},
	{
		key = "BunkerArchitect",
		kind = "GamePass",
		robloxId = 0,
		displayName = "Bunker Architect",
		description = "Save a room you like and build it again somewhere else.",
		category = "Passes",
		benefits = {
			"Save up to 3 rooms of 5 by 5 blocks as blueprints",
			"Build a saved room again with one press",
			"Futuristic collection: 7 pieces to build",
		},
		fine = `{PERMANENT} You still pay the normal cash and materials for everything a blueprint builds.`,
		pictures = {
			{ kind = "Structure", id = "HoloTable" },
			{ kind = "Structure", id = "SleepPod" },
			{ kind = "Structure", id = "FuturisticWall" },
		},
		grants = { collections = { "Futuristic" }, blueprints = 3 },
	},
	{
		key = "RobotAssistant",
		kind = "GamePass",
		robloxId = 0,
		displayName = "Robot Assistant",
		description = "A small helper that floats beside you and fetches what you dig.",
		category = "Passes",
		benefits = {
			"A robot that follows you",
			"Fetches loose rock and ore from twice as far away",
		},
		fine = `{PERMANENT} It does not dig, and what it fetches still needs room in your backpack.`,
		pictures = { { kind = "Look", id = "Robot" } },
		grants = { looks = { "Robot" } },
	},
	{
		key = "FounderPack",
		kind = "GamePass",
		robloxId = 0,
		displayName = "Founder Pack",
		description = "A thank-you for backing the game early.",
		category = "Passes",
		benefits = {
			"Founder tag over your head",
			"Steampunk collection: 7 pieces to build",
		},
		fine = `{PERMANENT} Looks only. It does not include the other passes.`,
		pictures = {
			{ kind = "Structure", id = "BrassBoiler" },
			{ kind = "Structure", id = "GearClock" },
			{ kind = "Structure", id = "SteampunkWall" },
		},
		grants = { collections = { "Steampunk" }, looks = { "FounderTag" } },
	},

	-- Developer products
	{
		key = "CashSmall",
		kind = "DeveloperProduct",
		robloxId = 0,
		displayName = "Pocket Money",
		description = "A little cash for the next few pieces.",
		category = "Supplies",
		benefits = { "$250 in-game cash" },
		fine = "Added at once. You can earn the same by digging and selling.",
		pictures = { { kind = "Icon", id = "Cash" } },
		reward = { kind = "Cash", amount = 250 },
	},
	{
		key = "CashMedium",
		kind = "DeveloperProduct",
		robloxId = 0,
		displayName = "Cash Box",
		description = "Enough to furnish a room.",
		category = "Supplies",
		benefits = { "$750 in-game cash" },
		fine = "Added at once. You can earn the same by digging and selling.",
		pictures = { { kind = "Icon", id = "Cash" } },
		reward = { kind = "Cash", amount = 750 },
	},
	{
		key = "CashLarge",
		kind = "DeveloperProduct",
		robloxId = 0,
		displayName = "Cash Safe",
		description = "A head start on your next project.",
		category = "Supplies",
		benefits = { "$2,000 in-game cash" },
		fine = "Added at once. Tools and bunker tiers still need the level and depth they always need.",
		pictures = { { kind = "Icon", id = "Cash" } },
		reward = { kind = "Cash", amount = 2000 },
	},
	{
		key = "EmergencySupplies",
		kind = "DeveloperProduct",
		robloxId = 0,
		displayName = "Emergency Supply Delivery",
		description = "A crate of building materials and supplies, straight to your storage.",
		category = "Supplies",
		benefits = { "8 Wood", "8 Stone", "8 Scrap", "4 Metal", "4 Supplies" },
		fine = "Added at once, even if your storage is full. All of it can be dug up or bought with cash.",
		pictures = {
			{ kind = "Material", id = "Supplies" },
			{ kind = "Material", id = "Wood" },
			{ kind = "Material", id = "Scrap" },
			{ kind = "Material", id = "Stone" },
		},
		reward = {
			kind = "Materials",
			amount = 0,
			materials = { Wood = 8, Stone = 8, Scrap = 8, Metal = 4, Supplies = 4 },
		},
	},
	{
		key = "DigBoost",
		kind = "DeveloperProduct",
		robloxId = 0,
		displayName = "Digging Boost",
		description = "Swing a little faster for a while.",
		category = "Boosts",
		benefits = { "Dig 25% faster for 30 minutes of play" },
		fine = PLAY_TIME,
		pictures = { { kind = "Tool", id = "Pickaxe" } },
		reward = { kind = "DigBoost", amount = 1800 },
	},
	{
		key = "ResourceBoost",
		kind = "DeveloperProduct",
		robloxId = 0,
		displayName = "Resource Boost",
		description = "Get a little more out of every haul.",
		category = "Boosts",
		benefits = { "Every 4th piece you pick up counts twice, for 30 minutes of play" },
		fine = `No luck involved: it is always the 4th piece. It does not change what you find. {PLAY_TIME}`,
		pictures = { { kind = "Material", id = "Copper" } },
		reward = { kind = "ResourceBoost", amount = 1800 },
	},
	{
		key = "ServerBoost",
		kind = "DeveloperProduct",
		robloxId = 0,
		displayName = "Server-Wide Resource Boost",
		description = "A treat for everyone in your server.",
		category = "Boosts",
		benefits = {
			"Every 4th piece that anyone in your server picks up counts twice, for 15 minutes",
			"Adds up with a Resource Boost",
		},
		fine = "No luck involved. The time only runs while you are in a server, so none of it is lost if you leave.",
		pictures = { { kind = "Material", id = "GlowCrystal" } },
		reward = { kind = "ServerBoost", amount = 900 },
	},
	{
		key = "RepairKit",
		kind = "DeveloperProduct",
		robloxId = 0,
		displayName = "Repair Kit",
		description = "Mends your whole bunker, whenever you decide.",
		category = "Services",
		benefits = { "1 kit that repairs everything in your bunker, once" },
		fine = "Kept until you use it on the Bunker page. It cannot be used while a disaster is on. A Repair Wrench does the same for free, one piece at a time.",
		pictures = { { kind = "Tool", id = "RepairWrench" } },
		reward = { kind = "RepairKit", amount = 1 },
	},
	{
		key = "ExtraQuests",
		kind = "DeveloperProduct",
		robloxId = 0,
		displayName = "Additional Daily Quests",
		description = "Three more daily quests for today.",
		category = "Services",
		benefits = { "3 more daily quests today" },
		fine = "Quests are not part of the game yet, so this cannot be bought.",
		pictures = { { kind = "Icon", id = "Quests" } },
		reward = { kind = "Quests", amount = 3 },
		-- Phase 8 takes this out once it has called PurchaseService.setReward("Quests", ...).
		comingSoon = "Opens together with daily quests",
	},
}

return table.freeze({
	offers = offers,

	-- What the boosts do. Every number here is also in the texts above, so change both.
	digSpeed = 1.25,
	bonusPieceEvery = 4,
	-- More than this cannot be bought ahead. A purchase that arrives anyway is still honored in full.
	mostBoostSeconds = 4 * 3600,

	robotReachFactor = 2,

	-- How often the server asks again which passes a player owns, for passes bought on the website and free
	-- trials that end.
	passCheckSeconds = 300,
	-- A purchase that arrives while the save is still loading waits this long.
	receiptWaitSeconds = 60,
	-- Receipts remembered for each player. Roblox stops sending one once it has been confirmed.
	receiptsKept = 200,
})
