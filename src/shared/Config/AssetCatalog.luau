--!strict
-- Connects gameplay ids to art and sound. Models are synced by Rojo into ReplicatedStorage.Assets, so
-- they need no upload. Sounds and images do: robloxId stays 0 until the file is uploaded, and
-- code must skip an entry whose robloxId is 0.

local CosmeticCatalog = require("./CosmeticCatalog")
local DisasterCatalog = require("./DisasterCatalog")

export type ModelRef = {
	model: string, -- File name in assets/models.
	variant: string?, -- A variant in AssetStyles. Nil keeps the saved look.
}

export type Sound = {
	robloxId: number,
	volume: number,
	looped: boolean,
}

local tools: { [string]: ModelRef } = {
	RustyShovel = { model = "Shovel", variant = "RustyTool" },
	SteelShovel = { model = "Shovel", variant = "SteelTool" },
	Pickaxe = { model = "Pickaxe" },
	PowerDrill = { model = "PowerDrill" },
	RepairWrench = { model = "RepairWrench" },
}

local structures: { [string]: ModelRef } = {
	WallPanel = { model = "WallPanel" },
	DoorwayWall = { model = "DoorwayWall" },
	FloorPanel = { model = "FloorPanel" },
	CeilingPanel = { model = "CeilingPanel" },
	SupportPillar = { model = "SupportPillar" },
	Ladder = { model = "Ladder" },
	Stairs = { model = "Stairs" },
	WallLamp = { model = "WallLamp" },
	BunkBed = { model = "BunkBed" },
	Table = { model = "Table" },
	Stool = { model = "Stool" },
	Shelf = { model = "Shelf" },
	BlastDoor = { model = "BlastDoor" },
	HandCrankGenerator = { model = "HandCrankGenerator" },
	VentFan = { model = "VentFan" },
	StorageCrate = { model = "StorageCrate" },
	WaterPurifier = { model = "WaterPurifier" },
	MushroomFarm = { model = "MushroomFarm" },
	SpaceHeater = { model = "SpaceHeater" },
	SumpPump = { model = "SumpPump" },
	FuseBox = { model = "FuseBox" },
	JunctionBox = { model = "JunctionBox" },
	BatteryBank = { model = "BatteryBank" },
	ScrapBurner = { model = "ScrapBurner" },
	GeothermalPlant = { model = "GeothermalPlant" },
	WaterTank = { model = "WaterTank" },
	FoodLocker = { model = "FoodLocker" },
	AirChiller = { model = "AirChiller" },
}
for _, collection in CosmeticCatalog do
	for _, piece in collection.pieces do
		structures[piece.id] = {
			model = piece.model or structures[piece.base].model,
			variant = collection.id,
		}
	end
end

for _, disaster in DisasterCatalog do
	structures[`Trophy{disaster.id}`] = { model = "Trophy", variant = disaster.id }
end

-- The loose piece a player picks up after breaking a cell.
local pickups: { [string]: ModelRef } = {
	Dirt = { model = "RockChunk", variant = "Dirt" },
	Clay = { model = "RockChunk", variant = "Clay" },
	Stone = { model = "RockChunk", variant = "Stone" },
	Copper = { model = "OreChunk", variant = "Copper" },
	Iron = { model = "OreChunk", variant = "Iron" },
	GlowCrystal = { model = "OreChunk", variant = "GlowCrystal" },
	Wood = { model = "OreChunk", variant = "Wood" },
	Scrap = { model = "OreChunk", variant = "Scrap" },
	Supplies = { model = "OreChunk", variant = "Supplies" },
}

-- What sits on the exposed face of an ore cell.
local deposits: { [string]: ModelRef } = {
	Copper = { model = "OreDeposit", variant = "Copper" },
	Iron = { model = "OreDeposit", variant = "Iron" },
	GlowCrystal = { model = "CrystalCluster" },
	Wood = { model = "OreDeposit", variant = "Wood" },
	Scrap = { model = "OreDeposit", variant = "Scrap" },
	Supplies = { model = "OreDeposit", variant = "Supplies" },
}

-- The rock that falls from a ceiling.
local rubble: ModelRef = { model = "RubblePile", variant = "Stone" }

-- Keys match file names in assets/audio.
local sounds: { [string]: Sound } = {
	DigSoil = { robloxId = 0, volume = 0.6, looped = false },
	DigStone = { robloxId = 0, volume = 0.6, looped = false },
	DigOre = { robloxId = 0, volume = 0.6, looped = false },
	CellBreak = { robloxId = 0, volume = 0.7, looped = false },
	CoinPayout = { robloxId = 0, volume = 0.6, looped = false },
	PlaceStructure = { robloxId = 0, volume = 0.6, looped = false },
	RemoveStructure = { robloxId = 0, volume = 0.6, looped = false },
	ActionDenied = { robloxId = 0, volume = 0.5, looped = false },
	Siren = { robloxId = 0, volume = 0.35, looped = true },
	StormWind = { robloxId = 0, volume = 0.5, looped = true },
	GeneratorLoop = { robloxId = 0, volume = 0.3, looped = true },
	FanLoop = { robloxId = 0, volume = 0.25, looped = true },
}

-- Keys match file names in assets/images. All are white, so ImageColor3 can tint them.
-- Sounds that come with every Roblox client. A name that is also in `sounds` is used only until our
-- own file is uploaded. Siren is a short tone, which the client repeats at two pitches.
export type BuiltInSound = { asset: string, speed: number, volume: number, looped: boolean }
local builtInSounds: { [string]: BuiltInSound } = {
	Siren = {
		asset = "rbxasset://sounds/volume_slider.ogg",
		speed = 0.7,
		volume = 0.5,
		looped = false,
	},
	StormWind = {
		asset = "rbxasset://sounds/action_falling.ogg",
		speed = 0.6,
		volume = 0.5,
		looped = true,
	},
	Thunder = {
		asset = "rbxasset://sounds/impact_explosion_03.mp3",
		speed = 0.7,
		volume = 0.6,
		looped = false,
	},
	Impact = {
		asset = "rbxasset://sounds/impact_explosion_03.mp3",
		speed = 0.5,
		volume = 0.8,
		looped = false,
	},
	Rockfall = {
		asset = "rbxasset://sounds/impact_explosion_03.mp3",
		speed = 1.3,
		volume = 0.35,
		looped = false,
	},
	-- Machines. They play from the machine itself, so they are much quieter than the weather.
	GeneratorLoop = {
		asset = "rbxasset://sounds/action_falling.ogg",
		speed = 0.35,
		volume = 0.35,
		looped = true,
	},
	FanLoop = {
		asset = "rbxasset://sounds/action_falling.ogg",
		speed = 0.9,
		volume = 0.18,
		looped = true,
	},
	PumpLoop = {
		asset = "rbxasset://sounds/action_swim.mp3",
		speed = 0.6,
		volume = 0.25,
		looped = true,
	},
}

local images: { [string]: { robloxId: number } } = {
	Cash = { robloxId = 0 },
	Backpack = { robloxId = 0 },
	Power = { robloxId = 0 },
	Air = { robloxId = 0 },
	Water = { robloxId = 0 },
	Food = { robloxId = 0 },
	Warning = { robloxId = 0 },
	Integrity = { robloxId = 0 },
	Heat = { robloxId = 0 },
	Build = { robloxId = 0 },
	Dig = { robloxId = 0 },
	Locked = { robloxId = 0 },
}

return {
	tools = tools,
	structures = structures,
	pickups = pickups,
	deposits = deposits,
	rubble = rubble,
	sounds = sounds,
	builtInSounds = builtInSounds,
	images = images,
}
