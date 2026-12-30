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
	Ladder = true,
	Stairs = true,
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
		id = "animation.DigSwing",
		category = "Animations",
		description = "Overhead swing shared by the shovels and the pickaxe",
		systems = "Tools, digging",
		blockedBy = "Studio's Animation Editor and an upload from the game owner's account",
		phase = "Prototype",
	},
	{
		id = "animation.DrillHold",
		category = "Animations",
		description = "Two-handed hold for the Power Drill",
		systems = "Tools, digging",
		blockedBy = "Studio's Animation Editor and an upload from the game owner's account",
		phase = "Prototype",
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
		id = "effect.Storm",
		category = "Weather",
		description = "Rain, lightning flash and darker sky for the thunderstorm",
		systems = "Disasters",
		blockedBy = "Studio, to tune particles and lighting by eye",
		phase = "Disasters",
	},
	{
		id = "effect.Blizzard",
		category = "Weather",
		description = "Snow, white fog and frost tint",
		systems = "Disasters",
		blockedBy = "Studio, to tune particles and lighting by eye",
		phase = "Disasters",
	},
	{
		id = "disaster.FloodWater",
		category = "Natural disasters",
		description = "Rising water plane with a foam edge",
		systems = "Disasters",
		blockedBy = "The disaster system",
		phase = "Disasters",
	},
	{
		id = "disaster.Meteor",
		category = "Natural disasters",
		description = "Falling rock with a trail, plus a shallow crater",
		systems = "Disasters",
		blockedBy = "The disaster system",
		phase = "Disasters",
	},
	{
		id = "disaster.QuakeCracks",
		category = "Natural disasters",
		description = "Crack decals for walls and ceilings in three stages",
		systems = "Disasters, ceiling support",
		blockedBy = "The disaster system and an image upload",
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
	{
		id = "set.Luxury",
		category = "Luxury interiors",
		description = "Sofa, chandelier, wall art and marble finish",
		systems = "Cosmetics",
		blockedBy = "Nothing. Waits until the prototype is playable",
		phase = "Cosmetics",
	},
	{
		id = "set.RetroAtomic",
		category = "Retro interiors",
		description = "Rounded fridge, starburst clock, console radio and checker floor",
		systems = "Cosmetics",
		blockedBy = "Nothing. Waits until the prototype is playable",
		phase = "Cosmetics",
	},
	{
		id = "set.Military",
		category = "Military interiors",
		description = "Map table, lockers, radio desk and cot",
		systems = "Cosmetics",
		blockedBy = "Nothing. Waits until the prototype is playable",
		phase = "Cosmetics",
	},
	{
		id = "set.Futuristic",
		category = "Futuristic interiors",
		description = "Light-strip walls, sleep pod and holo table",
		systems = "Cosmetics",
		blockedBy = "Nothing. Waits until the prototype is playable",
		phase = "Cosmetics",
	},
	{
		id = "set.Steampunk",
		category = "Steampunk interiors",
		description = "Brass boiler, gear wall and pipe lamp",
		systems = "Cosmetics",
		blockedBy = "Nothing. Waits until the prototype is playable",
		phase = "Cosmetics",
	},
	{
		id = "set.CozyShelter",
		category = "Furniture",
		description = "Rug, armchair, quilt, bookcase and string lights",
		systems = "Cosmetics",
		blockedBy = "Nothing. Waits until the prototype is playable",
		phase = "Cosmetics",
	},
}

return { planned = planned, checkedInStudio = checkedInStudio }
