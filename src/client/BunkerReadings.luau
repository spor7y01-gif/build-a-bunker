--!strict
-- Reads what LifeSupportService publishes about a bunker, and works out how good each reading is. The
-- meters on screen and the Systems tab both use this, so they always agree.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LifeSupportConfig = require(Shared.Config.LifeSupportConfig)
local UiTheme = require(Shared.Config.UiTheme)
local PlotSpace = require(Shared.Util.PlotSpace)

export type Level = "Good" | "Low" | "Bad"
export type Reading = {
	name: string,
	value: string, -- Short enough for a meter.
	share: number, -- From 0 to 1.
	level: Level,
	detail: string, -- What is going on and what to do, for the Systems tab.
}

local COLORS: { [Level]: string } = {
	Good = UiTheme.color.good,
	Low = UiTheme.color.warn,
	Bad = UiTheme.color.bad,
}

local localPlayer = Players.LocalPlayer

local BunkerReadings = { COLORS = COLORS }

function BunkerReadings.contents(plotId: number): Instance?
	local world = Workspace:FindFirstChild("World")
	return if world then world:FindFirstChild(`Bunker{plotId}`) else nil
end

-- The plot the player is under, or nil on the surface.
function BunkerReadings.plotHere(): number?
	local character = localPlayer.Character
	if not character then
		return nil
	end
	local plotId, cell = PlotSpace.locate(character:GetPivot().Position)
	return if cell then plotId else nil
end

local function stateOf(plotId: number): Instance?
	local states = ReplicatedStorage:FindFirstChild("PlotStates")
	return if states then states:FindFirstChild(tostring(plotId)) else nil
end

function BunkerReadings.mayControl(plotId: number): boolean
	local state = stateOf(plotId)
	return state ~= nil
		and (
			state:GetAttribute("OwnerUserId") == localPlayer.UserId
			or state:GetAttribute(`Builder_{localPlayer.UserId}`) == true
		)
end

-- The player's own plot.
function BunkerReadings.ownPlot(): number?
	local states = ReplicatedStorage:FindFirstChild("PlotStates")
	if states then
		for _, state in states:GetChildren() do
			if state:GetAttribute("OwnerUserId") == localPlayer.UserId then
				return tonumber(state.Name)
			end
		end
	end
	return nil
end

function BunkerReadings.number(contents: Instance, name: string): number
	local value = contents:GetAttribute(`Sys_{name}`)
	return if type(value) == "number" then value else 0
end

local function signed(value: number): string
	return if value > 0 then `+{value}` else tostring(value)
end

local function shareOf(value: number, most: number): number
	return if most > 0 then math.clamp(value / most, 0, 1) else 0
end

-- In the order a player should look at them. What the bunker does not have yet is left out.
function BunkerReadings.read(contents: Instance): { Reading }
	local function get(name: string): number
		return BunkerReadings.number(contents, name)
	end
	local list: { Reading } = {}
	local function add(reading: Reading)
		table.insert(list, reading)
	end

	local made, wanted = get("PowerMade"), get("PowerWanted")
	local charge, chargeStorage = get("Charge"), get("ChargeStorage")
	if made > 0 or wanted > 0 or chargeStorage > 0 then
		local short = made < wanted
		local onBattery = short and charge > 0
		add({
			name = "Power",
			value = `{wanted}/{made}`,
			share = if made > 0 then math.clamp(wanted / made, 0, 1) else 1,
			level = if not short then "Good" elseif onBattery then "Low" else "Bad",
			detail = `Your machines need {wanted} and your generators make {made}. `
				.. (
					if not short
						then "That is enough."
						elseif onBattery then "The batteries make up the difference for now."
						else "Add a generator, upgrade one, or switch something off."
				),
		})
	end
	if chargeStorage > 0 then
		local flow = get("ChargeFlow")
		add({
			name = "Battery",
			value = `{math.floor(shareOf(charge, chargeStorage) * 100)}%`,
			share = shareOf(charge, chargeStorage),
			level = if charge > chargeStorage * 0.25
				then "Good"
				elseif charge > 0 or flow > 0 then "Low"
				else "Bad",
			detail = if flow > 0 and charge < chargeStorage
				then `Filling with {flow} spare power.`
				elseif
					flow < 0 and charge > 0
				then `Lasts about {math.ceil(charge / -flow)} more minutes.`
				elseif charge > 0 then "Ready for when you need more than you make."
				else "Fills when your generators make more than you use.",
		})
	end
	local fuelStorage = get("FuelStorage")
	if fuelStorage > 0 then
		local fuel = get("Fuel")
		add({
			name = "Fuel",
			value = `{math.ceil(fuel)}/{fuelStorage}`,
			share = shareOf(fuel, fuelStorage),
			level = if fuel > fuelStorage * 0.25 then "Good" elseif fuel > 0 then "Low" else "Bad",
			detail = "Scrap Burners stop without it. They burn less when less power is needed.",
		})
	end

	local air = get("Air")
	add({
		name = "Air",
		value = `{air}%`,
		share = air / 100,
		level = if air >= LifeSupportConfig.freshFrom
			then "Good"
			elseif air >= LifeSupportConfig.stuffyBelow then "Low"
			else "Bad",
		detail = `Your bunker needs {get("AirUsed")} and gets {get("AirMade")}. ` .. (if air
				>= LifeSupportConfig.freshFrom
			then "Every dug block needs a little more."
			elseif air >= LifeSupportConfig.stuffyBelow then "Build a Vent Fan soon."
			else "Stuffy air slows everyone down. Build a Vent Fan."),
	})
	for _, store in { "Water", "Food" } do
		local amount, storage, flow = get(store), get(`{store}Storage`), get(`{store}Flow`)
		add({
			name = store,
			value = `{math.floor(amount)}/{storage}`,
			share = shareOf(amount, storage),
			-- Going without is never dangerous, so it is never shown as bad.
			level = if amount > 0 then "Good" else "Low",
			detail = `{signed(flow)} a minute. `
				.. (
					if amount > 0
						then "Digging earns a little more XP, and people heal here in a disaster."
						else `Without {string.lower(store)} you miss a small XP bonus. Nobody goes hungry or thirsty.`
				),
		})
	end
	local temperature = get("Temperature")
	local cold, hot =
		temperature < LifeSupportConfig.coldBelow, temperature >= LifeSupportConfig.hotFrom
	add({
		name = "Heat",
		value = `{temperature}°C`,
		share = math.clamp((temperature + 10) / 50, 0, 1),
		level = if temperature <= LifeSupportConfig.freezesAt
				or temperature >= LifeSupportConfig.overheatsAt
			then "Bad"
			elseif cold or hot then "Low"
			else "Good",
		detail = if cold
			then "Shut a Blast Door or run a Space Heater. Pipes and crops stop below zero."
			elseif hot then "Machines give off too much heat. Build an Air Chiller."
			else "Comfortable.",
	})
	local integrity = get("Integrity")
	add({
		name = "Structure",
		value = `{integrity}%`,
		share = integrity / 100,
		level = if integrity >= 85 then "Good" elseif integrity >= 50 then "Low" else "Bad",
		detail = if integrity >= 85
			then "Solid. Wide ceilings and broken walls make disasters hit harder."
			else "Disasters hit harder here. Put Support Pillars under wide ceilings and repair broken pieces.",
	})
	return list
end

return BunkerReadings
