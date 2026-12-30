--!strict
-- How a bunker's stores, air and temperature change over time. BunkerSystems says what the machines make
-- and use, and this adds it up. Nothing here can hurt a player.

local LifeSupportConfig = require("../Config/LifeSupportConfig")
local BunkerSystems = require("./BunkerSystems")

type Report = BunkerSystems.Report
type Conditions = BunkerSystems.Conditions

export type State = {
	charge: number,
	fuel: number,
	water: number,
	food: number,
	air: number, -- 0 to 100.
	temperature: number, -- Degrees Celsius.
	trippedSeconds: number, -- Until the power comes back.
	off: { [number]: boolean }, -- Machines that somebody switched off, by placement.
}

-- What is going on around the machines.
export type Surroundings = {
	people: number,
	chill: number, -- Degrees that a blizzard takes away from an open bunker.
	airShare: number, -- How much of the air from the stairs can still be used, from 0 to 1.
	floodedLayer: number?,
}

-- What is saved. Air and temperature are not, because they recover within a minute.
export type Saved = {
	charge: number,
	fuel: number,
	water: number,
	food: number,
	off: string, -- Positions in the saved layout: "3,7".
}

local LifeSupport = {}

-- Placement ids are positions in the layout right after loading.
function LifeSupport.load(saved: any): State
	local function amount(name: string): number
		local value = if type(saved) == "table" then saved[name] else nil
		-- The comparisons also fail for NaN.
		return if type(value) == "number" and value >= 0 and value < 1e6 then value else 0
	end
	local off: { [number]: boolean } = {}
	if type(saved) == "table" and type(saved.off) == "string" then
		for position in string.gmatch(saved.off, "%d+") do
			off[tonumber(position) :: number] = true
		end
	end
	return {
		charge = amount("charge"),
		fuel = amount("fuel"),
		water = amount("water"),
		food = amount("food"),
		air = 100,
		temperature = LifeSupportConfig.comfortTemperature,
		trippedSeconds = 0,
		off = off,
	}
end

-- `ids` is the order in which the layout is saved.
function LifeSupport.save(state: State, ids: { number }): Saved
	local off: { string } = {}
	for position, id in ids do
		if state.off[id] then
			table.insert(off, tostring(position))
		end
	end
	local function short(value: number): number
		return math.round(value * 10) / 10
	end
	return {
		charge = short(state.charge),
		fuel = short(state.fuel),
		water = short(state.water),
		food = short(state.food),
		off = table.concat(off, ","),
	}
end

-- How much air a minute comes in, and how much is needed.
function LifeSupport.airBalance(report: Report, around: Surroundings): (number, number)
	local config = LifeSupportConfig
	local natural = config.naturalAir * around.airShare
	if report.sealedCells > 0 then
		natural *= config.sealedAirShare
	end
	local need = math.min(report.openCells, config.mostAirCells) * config.airPerCell
		+ around.people * config.airPerPerson
		+ report.airUsed
	return natural + report.airMade, need
end

-- Where the temperature is heading.
function LifeSupport.targetTemperature(report: Report, around: Surroundings): number
	local config = LifeSupportConfig
	local rock = math.min(
		config.rockCooling + report.openCells * config.rockCoolingPerCell,
		config.mostRockCooling
	)
	local excess = math.max(0, report.wasteHeat - rock - report.cooling)
	local chill = around.chill * (if report.sealedCells > 0 then config.sealedChillShare else 1)
	-- Heaters switch themselves down when it is warm enough, so they never overheat a bunker.
	local cold = math.max(0, chill - report.warmth * config.degreesPerWarmth)
	return config.comfortTemperature + excess * config.degreesPerHeat - cold
end

local function toward(value: number, target: number, step: number): number
	return if value < target then math.min(target, value + step) else math.max(target, value - step)
end

-- Whether a store can be used. One that ran dry has to fill up a little first.
local function usable(before: boolean, amount: number, storage: number): boolean
	if amount <= 0 then
		return false
	end
	return before or amount >= storage * LifeSupportConfig.refilledShare
end

-- Moves everything on by some seconds, and returns what that means for the machines.
function LifeSupport.step(
	state: State,
	report: Report,
	around: Surroundings,
	before: Conditions,
	seconds: number
): Conditions
	local config = LifeSupportConfig
	local minutes = seconds / 60
	local function fill(value: number, perMinute: number, storage: number): number
		return math.clamp(value + perMinute * minutes, 0, storage)
	end

	state.trippedSeconds = math.max(0, state.trippedSeconds - seconds)
	local charging = state.charge < report.chargeStorage
	state.fuel = fill(
		state.fuel,
		-(if charging then report.fuelUsedCharging else report.fuelUsed),
		report.fuelStorage
	)
	state.charge = fill(state.charge, report.chargeFlow, report.chargeStorage)
	state.water = fill(
		state.water,
		report.waterMade - report.waterUsed - around.people * config.drinksPerPerson,
		report.waterStorage
	)
	state.food =
		fill(state.food, report.foodMade - around.people * config.eatsPerPerson, report.foodStorage)

	local air, need = LifeSupport.airBalance(report, around)
	local fresh = if need > 0 then math.clamp(air / need, 0, 1) * 100 else 100
	local perMinute = if fresh > state.air then config.airRisePerMinute else config.airFallPerMinute
	state.air = toward(state.air, fresh, perMinute * minutes)

	local target = LifeSupport.targetTemperature(report, around)
	state.temperature =
		toward(state.temperature, target, config.temperatureChangePerMinute * minutes)

	local degrees = state.temperature
	return {
		charged = usable(before.charged, state.charge, report.chargeStorage),
		fueled = usable(before.fueled, state.fuel, 0),
		watered = usable(before.watered, state.water, report.waterStorage),
		frozen = degrees <= (if before.frozen then config.thawsAt else config.freezesAt),
		hot = degrees >= config.hotFrom,
		overheated = degrees >= (if before.overheated then config.coolsAt else config.overheatsAt),
		tripped = state.trippedSeconds > 0,
		floodedLayer = around.floodedLayer,
	}
end

function LifeSupport.sameConditions(a: Conditions, b: Conditions): boolean
	return a.charged == b.charged
		and a.fueled == b.fueled
		and a.watered == b.watered
		and a.frozen == b.frozen
		and a.hot == b.hot
		and a.overheated == b.overheated
		and a.tripped == b.tripped
		and a.floodedLayer == b.floodedLayer
end

function LifeSupport.isComfortable(state: State): boolean
	return state.air >= LifeSupportConfig.freshFrom
		and state.temperature >= LifeSupportConfig.coldBelow
		and state.temperature < LifeSupportConfig.hotFrom
end

-- What digging in this bunker earns, compared with a bare hole.
function LifeSupport.xpFactor(state: State): number
	local config = LifeSupportConfig
	local hasWater, hasFood = state.water > 0, state.food > 0
	return 1
		+ (if hasWater then config.waterXpShare else 0)
		+ (if hasFood then config.foodXpShare else 0)
		+ (
			if hasWater
					and hasFood
					and LifeSupport.isComfortable(state)
				then config.comfortXpShare
				else 0
		)
end

-- How hard disasters hit a bunker, by how well it is built.
function LifeSupport.damageFactor(integrity: number): number
	return 1 + (LifeSupportConfig.weakDamageFactor - 1) * (1 - integrity)
end

-- The highest layer whose floor has enough water on it to stop machines. `surface` is how deep below the
-- top of the first layer the water stands, in layers.
function LifeSupport.floodedLayer(surface: number?, cellStuds: number): number?
	if not surface then
		return nil
	end
	-- The floor of layer y is at y + 1.
	local layer = math.ceil(surface + LifeSupportConfig.floodedDepthStuds / cellStuds) - 1
	return math.max(0, layer)
end

return LifeSupport
