--!strict
-- Assets that are not finished, and models a person has checked in Studio. scripts/assets/build turns
-- this and the recipes into docs/ASSET_INDEX.md.

export type Planned = {
	id: string,
	category: string,
	description: string,
	systems: string,
	blockedBy: string, -- What is missing, or "Nothing" when it only waits its turn.
	phase: string,
}

-- Add a model id here once someone has placed it in Studio and it looks and behaves correctly.
local checkedInStudio: { [string]: boolean } = {
	AirChiller = true,
	Armchair = true,
	BatteryBank = true,
	BlastDoor = true,
	Bookcase = true,
	BrassBoiler = true,
	BunkBed = true,
	CeilingPanel = true,
	DoorwayWall = true,
	FieldLocker = true,
	FloorPanel = true,
	FoodLocker = true,
	GearClock = true,
	GrandPiano = true,
	HandCrankGenerator = true,
	HardHat = true,
	HelperRobot = true,
	HoloTable = true,
	Ladder = true,
	MapTable = true,
	Pickaxe = true,
	PowerDrill = true,
	RetroFridge = true,
	RetroRadio = true,
	ScrapBurner = true,
	Shelf = true,
	Shovel = true,
	SleepPod = true,
	SpaceHeater = true,
	Stairs = true,
	Stool = true,
	StorageCrate = true,
	Table = true,
	VelvetSofa = true,
	VentFan = true,
	Trophy = true,
	WallLamp = true,
	WallPanel = true,
	WaterTank = true,
}

local planned: { Planned } = {
	{
		id = "surface.PlotAndHubKit",
		category = "Surface environments",
		description = "Detail pass on the plot borders, bunker entrance, hub buildings and scenery",
		systems = "Phase 1 world",
		blockedBy = "Nothing. The first version is built in code in src/server/World",
		phase = "After prototype",
	},
	{
		id = "underground.CaveDressing",
		category = "Underground environments",
		description = "Roots, stalactites and pebbles for exposed cell faces",
		systems = "Digging",
		blockedBy = "Exposed-face rendering, so the part cost can be measured",
		phase = "After prototype",
	},
	{
		id = "effect.DigDust",
		category = "Environmental effects",
		description = "Short dust and chip burst in the color of the broken material",
		systems = "Digging",
		blockedBy = "Studio, to tune particles by eye",
		phase = "Prototype",
	},
	{
		id = "disaster.QuakeCracks",
		category = "Natural disasters",
		description = "Crack decals for walls and ceilings in three stages",
		systems = "Disasters, ceiling support",
		blockedBy = "Image upload from the game owner's account",
		phase = "Disasters",
	},
	{
		id = "texture.HazardStripe",
		category = "Textures and materials",
		description = "Tiling hazard stripe for doors and machine edges",
		systems = "Construction",
		blockedBy = "Image upload from the game owner's account",
		phase = "After prototype",
	},
	{
		id = "ui.PanelKit",
		category = "UI and HUD design",
		description = "Panel, button, meter and slot styles built from Roblox UI objects",
		systems = "Phase 6 interface",
		blockedBy = "The interface work",
		phase = "Interface",
	},
	{
		id = "sound.Music",
		category = "Sound design",
		description = "Calm underground loop and a tense disaster loop",
		systems = "Ambience, disasters",
		blockedBy = "A composer or music tool. Generated tones are not good enough for music",
		phase = "After prototype",
	},
	{
		id = "marketing.IconAndThumbnails",
		category = "Roblox thumbnails",
		description = "Game icon and three thumbnails showing real play",
		systems = "Game page",
		blockedBy = "A playable build to capture in Studio",
		phase = "Release",
	},
}

return { planned = planned, checkedInStudio = checkedInStudio }
