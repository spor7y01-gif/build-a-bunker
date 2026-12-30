--!strict
-- Every disaster that can strike the server. DisasterService runs them from what is written here and
-- never checks for one by name. To add one:
--   1. Add an entry here.
--   2. Add src/server/Disasters/<id>.luau, which says what it does while it is active.
-- The warning, sky, rewards, results and achievement then work without more code.

export type Reward = { cash: number, xp: number, materials: { [string]: number } }

export type Sky = {
	clockTime: number,
	brightness: number,
	ambientHex: string,
	cloudHex: string, -- The sky is overcast in this color.
	airHex: string,
	airDensity: number, -- 0.28 is a clear day.
	airHaze: number,
	tintHex: string, -- Over the whole picture. White changes nothing.
	precipitation: "None" | "Rain" | "Snow",
	windVolume: number,
	surfaceWaterStuds: number, -- How deep the surface stands under water. 0 is dry.
}

export type Disaster = {
	id: string,
	displayName: string,
	warning: string, -- What is coming, in one line.
	advice: string, -- What to do about it, in one line.
	colorHex: string,
	rarity: "Common" | "Uncommon" | "Rare",
	severity: number, -- 1 to 5, shown to players.
	weight: number, -- Relative chance of being picked.
	minLevel: number, -- Someone in the server must have this level.

	preparationSeconds: number,
	activeSeconds: number,
	recoverySeconds: number,

	damageKind: "Electric" | "Water" | "Quake" | "Cold" | "Impact", -- See DisasterConfig.vulnerability.
	-- What helps a bunker, in the order a player should do it. The ids are in BunkerChecks.
	checks: { { id: string, label: string } },
	sky: Sky,
	tuning: { [string]: number }, -- Read only by the disaster's own module.

	reward: Reward, -- At normal difficulty, before bonuses.
	achievement: { displayName: string, survive: number, reward: Reward },
}

local disasters: { Disaster } = {
	{
		id = "Thunderstorm",
		displayName = "Thunderstorm",
		warning = "Lightning hits the surface and surges through machines.",
		advice = "Get underground. Outside, keep out of the glowing circles.",
		colorHex = "#8FA8FF",
		rarity = "Common",
		severity = 1,
		weight = 5,
		minLevel = 1,
		preparationSeconds = 40,
		activeSeconds = 60,
		recoverySeconds = 25,
		damageKind = "Electric",
		checks = {
			{ id = "Surge", label = "Fuse Boxes cover every machine" },
		},
		sky = {
			clockTime = 14.5,
			brightness = 0.9,
			ambientHex = "#6A7288",
			cloudHex = "#5A6070",
			airHex = "#6F7A90",
			airDensity = 0.5,
			airHaze = 6,
			tintHex = "#D5DCF2",
			precipitation = "Rain",
			windVolume = 0.35,
			surfaceWaterStuds = 0,
		},
		tuning = {
			strikeEverySeconds = 2,
			strikeAtPlayerChance = 0.65,
			strikeWarningSeconds = 1.5,
			strikeRadiusStuds = 9,
			strikeDamage = 45,
			surgeEverySeconds = 13,
			surgeDamage = 30,
			powerCutSeconds = 7,
		},
		reward = { cash = 90, xp = 30, materials = { Scrap = 2 } },
		achievement = {
			displayName = "Lightning Rod",
			survive = 5,
			reward = { cash = 200, xp = 100, materials = { Scrap = 5 } },
		},
	},
	{
		id = "FlashFlood",
		displayName = "Flash Flood",
		warning = "Water pours down the stairs and fills bunkers from the bottom.",
		advice = "Shut a Blast Door and leave the deep rooms. Never let the water close over you.",
		colorHex = "#4FB9F0",
		rarity = "Uncommon",
		severity = 2,
		weight = 3,
		minLevel = 1,
		preparationSeconds = 50,
		activeSeconds = 70,
		recoverySeconds = 25,
		damageKind = "Water",
		checks = {
			{ id = "Sealed", label = "A closed Blast Door behind the stairs" },
			{ id = "Drainage", label = "A powered Sump Pump" },
		},
		sky = {
			clockTime = 14,
			brightness = 1.1,
			ambientHex = "#76889A",
			cloudHex = "#7D8C99",
			airHex = "#7F97A6",
			airDensity = 0.48,
			airHaze = 6,
			tintHex = "#D8ECF2",
			precipitation = "Rain",
			windVolume = 0.25,
			surfaceWaterStuds = 2.2,
		},
		tuning = {
			-- Cells of water a second at normal difficulty: a base, plus a share of every dug cell.
			inflowBase = 0.16,
			inflowPerCell = 0.003,
			-- How much gets in when everything is behind closed doors.
			sealedInflowShare = 0.25,
			drownDamagePerSecond = 12,
			surfaceDamagePerSecond = 5,
			-- Anyone standing higher than this is out of the water on the surface.
			surfaceSafeHeightStuds = 6,
			soakEverySeconds = 5,
			soakDamage = 8,
		},
		reward = { cash = 130, xp = 45, materials = { Wood = 3 } },
		achievement = {
			displayName = "High and Dry",
			survive = 3,
			reward = { cash = 300, xp = 150, materials = { Wood = 8 } },
		},
	},
	{
		id = "Earthquake",
		displayName = "Earthquake",
		warning = "The ground shakes. Bare and wide ceilings come down.",
		advice = "Wait under a Ceiling in a small room, and step away when dust falls.",
		colorHex = "#D9A066",
		rarity = "Uncommon",
		severity = 3,
		weight = 3,
		minLevel = 1,
		preparationSeconds = 35,
		activeSeconds = 48,
		recoverySeconds = 30,
		damageKind = "Quake",
		checks = {
			{ id = "Supports", label = "No ceiling wider than 4 blocks without a pillar" },
			{ id = "Undamaged", label = "Nothing already broken" },
		},
		sky = {
			clockTime = 15.6,
			brightness = 1.5,
			ambientHex = "#857868",
			cloudHex = "#B79A74",
			airHex = "#C2A47C",
			airDensity = 0.44,
			airHaze = 5,
			tintHex = "#FFF0DC",
			precipitation = "None",
			windVolume = 0.1,
			surfaceWaterStuds = 0,
		},
		tuning = {
			shockEverySeconds = 9,
			shockSeconds = 4,
			shockShake = 0.9,
			-- Share of a bunker's structures that each shock hurts.
			shockShare = 0.35,
			shockDamage = 14,
			fallWarningSeconds = 1.7,
			-- Rock falls near players from bare ceilings, and more from ceilings that are too wide.
			fallsPerPlayer = 2,
			fallDamage = 22,
			looseFallDamage = 45,
			looseFallsPerShock = 3,
			surfaceCracksPerPlayer = 1,
			crackRadiusStuds = 7,
			crackDamage = 28,
		},
		reward = { cash = 150, xp = 55, materials = { Stone = 3 } },
		achievement = {
			displayName = "Solid Ground",
			survive = 3,
			reward = { cash = 350, xp = 180, materials = { Stone = 8 } },
		},
	},
	{
		id = "Blizzard",
		displayName = "Blizzard",
		warning = "The cold gets into everything. Deep rock stays warm.",
		advice = "Shut the door, then stay near a Space Heater, near other people, or go deep.",
		colorHex = "#BFE9F5",
		rarity = "Uncommon",
		severity = 3,
		weight = 3,
		minLevel = 1,
		preparationSeconds = 50,
		activeSeconds = 75,
		recoverySeconds = 25,
		damageKind = "Cold",
		checks = {
			{ id = "Sealed", label = "A closed Blast Door behind the stairs" },
			{ id = "Heat", label = "A powered Space Heater" },
		},
		sky = {
			clockTime = 11,
			brightness = 1.4,
			ambientHex = "#8C9CB0",
			cloudHex = "#DFE9F2",
			airHex = "#E6F1F8",
			airDensity = 0.72,
			airHaze = 8,
			tintHex = "#DCEBFA",
			precipitation = "Snow",
			windVolume = 0.6,
			surfaceWaterStuds = 0,
		},
		tuning = {
			-- Warmth runs from 100 to 0. These are lost each second at normal difficulty.
			surfaceChill = 6,
			exposedChill = 2.6,
			sealedChill = 1.1,
			-- These are gained each second.
			warmthPerLayer = 0.09,
			warmthPerCompanion = 0.3,
			companionStuds = 14,
			mostCompanions = 3,
			frozenDamagePerSecond = 6,
			-- Machines away from a heater freeze.
			frostEverySeconds = 14,
			frostDamage = 18,
			-- Degrees that an open bunker loses. Below zero, water pipes and crops freeze.
			bunkerChill = 24,
		},
		reward = { cash = 150, xp = 55, materials = { Supplies = 1 } },
		achievement = {
			displayName = "Cabin Fever",
			survive = 3,
			reward = { cash = 350, xp = 180, materials = { Supplies = 2 } },
		},
	},
	{
		id = "MeteorShower",
		displayName = "Meteor Shower",
		warning = "Burning rock hits the surface and shakes the top layers.",
		advice = "Go deep, or strengthen your ceilings. Afterwards, collect the glowing pieces outside.",
		colorHex = "#FF8A4F",
		rarity = "Rare",
		severity = 4,
		weight = 2,
		minLevel = 3,
		preparationSeconds = 45,
		activeSeconds = 60,
		recoverySeconds = 45,
		damageKind = "Impact",
		checks = {
			{ id = "Deep", label = "A room at layer 4 or deeper" },
			{ id = "Ceilings", label = "Ceilings on most of the top 3 layers" },
		},
		sky = {
			clockTime = 17.7,
			brightness = 1.1,
			ambientHex = "#7A5A5C",
			cloudHex = "#5E3030",
			airHex = "#A8553A",
			airDensity = 0.4,
			airHaze = 4,
			tintHex = "#FFE2D0",
			precipitation = "None",
			windVolume = 0.2,
			surfaceWaterStuds = 0,
		},
		tuning = {
			impactEverySeconds = 1.4,
			impactAtPlayerChance = 0.4,
			impactAtPlotChance = 0.4,
			impactWarningSeconds = 2.4,
			impactRadiusStuds = 13,
			impactDamage = 80,
			-- How far a hit on a plot reaches down and sideways, in cells.
			shockLayers = 3,
			shockReachCells = 2,
			shockDamage = 45,
			shockPlayerDamage = 18,
			mostFragments = 16,
			-- Dust gets into the air that comes down the stairs. Vent Fans filter it.
			dustyAirShare = 0.3,
		},
		reward = { cash = 220, xp = 80, materials = { Metal = 1 } },
		achievement = {
			displayName = "Stargazer",
			survive = 3,
			reward = { cash = 600, xp = 250, materials = { Metal = 3 } },
		},
	},
}

return disasters
