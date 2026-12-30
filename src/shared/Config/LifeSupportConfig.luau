--!strict
-- How a bunker's power, air, water, food and temperature behave. What each machine makes and uses is
-- in StructureCatalog. All rates are per minute, except power, which is a level like watts.

-- Something a player carries that can be put into the bunker's stores.
export type Supply = {
	id: string,
	takes: { [string]: number }, -- Materials for one helping.
	gives: { [string]: number }, -- By store: fuel, water or food.
}

local supplies: { Supply } = {
	{ id = "Fuel", takes = { Scrap = 1 }, gives = { fuel = 3 } },
	{ id = "Rations", takes = { Supplies = 1 }, gives = { water = 10, food = 10 } },
}

return table.freeze({
	stepSeconds = 1,
	supplies = supplies,

	-- Power reaches this far from each generator, battery and Junction Box, in cells sideways and in
	-- layers up and down. Junction Boxes in reach pass it on. There are no wires to lay.
	powerReachCells = 5,
	powerReachLayers = 3,
	-- Something that ran out counts as back only when this share of its store is filled again. Without
	-- it, machines would switch on and off every second.
	refilledShare = 0.15,

	-- Worn machines still run, but give less.
	wornBelow = 0.7,
	wornOutput = 0.7,
	-- Running a machine wears it by this share of its durability each minute, down to a limit. Only
	-- disasters can break one.
	wearShare = 0.004,
	wearDownTo = 0.5,
	hotWearFactor = 3,
	-- A generator that burns fuel with little to do still burns this share.
	idleFuelShare = 0.2,
	wearEverySeconds = 60,

	-- What a bunker stores before any tank or locker.
	baseWater = 20,
	baseFood = 20,

	-- Air. Every dug cell and person needs some. The open stairs bring in enough for a small bunker, and
	-- much less when a door is shut.
	airPerCell = 0.05,
	mostAirCells = 480,
	airPerPerson = 0.3,
	naturalAir = 4,
	sealedAirShare = 0.4,
	airRisePerMinute = 150,
	airFallPerMinute = 45,
	freshFrom = 70,
	stuffyBelow = 35,
	-- Nobody chokes, but stuffy air slows everyone down.
	normalWalkSpeed = 16,
	stuffyWalkSpeed = 12,

	-- Temperature in degrees Celsius. Machines give off heat, and rock takes some of it away.
	comfortTemperature = 18,
	rockCooling = 4,
	rockCoolingPerCell = 0.02,
	mostRockCooling = 10,
	degreesPerHeat = 4,
	-- What a Space Heater gives against the cold, for each point of its heat.
	degreesPerWarmth = 4,
	sealedChillShare = 0.4,
	temperatureChangePerMinute = 32,
	coldBelow = 10,
	hotFrom = 28,
	-- Pipes freeze and thaw at these, and machines overheat and recover at these.
	freezesAt = 0,
	thawsAt = 3,
	overheatsAt = 32,
	coolsAt = 29,
	hotGeneratorOutput = 0.75,

	-- People. Food and water are a bonus. Running out never hurts anyone.
	drinksPerPerson = 0.5,
	eatsPerPerson = 0.5,
	-- During a disaster, people in a stocked bunker heal, and use this much of both each second.
	healPerSecond = 2,
	healUses = 0.1,
	-- Extra experience for digging in a bunker with water, with food, and with both plus good air and a
	-- comfortable temperature.
	waterXpShare = 0.05,
	foodXpShare = 0.05,
	comfortXpShare = 0.05,

	-- A bunker with no structural integrity left takes this many times the damage from disasters.
	weakDamageFactor = 1.5,
	-- Each cell with too wide a ceiling counts this many times.
	looseCellWeight = 4,

	-- Water this deep on a floor stops the machines that stand on it.
	floodedDepthStuds = 3,

	-- Helpings a player can add at once.
	mostHelpings = 5,
})
