--!strict
-- What a machine can be doing, and what to tell a player about it. BunkerSystems decides which one
-- applies. The words matter as much as the color, because not everyone can tell the colors apart.

export type Status = {
	id: string,
	label: string, -- Fits on a sign over the machine.
	advice: string, -- What to do about it.
	colorHex: string,
	runs: boolean,
	-- Fault: shown over the machine and listed first. Warning: listed first. Fine: just listed.
	level: "Fine" | "Warning" | "Fault",
}

local GREEN, YELLOW, RED, GREY, BLUE = "#5CF27A", "#FFD23F", "#FF4B3A", "#7C8794", "#5AC8FF"

local list: { Status } = {
	{
		id = "Running",
		label = "Running",
		advice = "Working as it should.",
		colorHex = GREEN,
		runs = true,
		level = "Fine",
	},
	{
		id = "Worn",
		label = "Worn",
		advice = "It gives less until you repair it.",
		colorHex = YELLOW,
		runs = true,
		level = "Warning",
	},
	{
		id = "Hot",
		label = "Running hot",
		advice = "It makes less power and wears faster. Build an Air Chiller.",
		colorHex = YELLOW,
		runs = true,
		level = "Warning",
	},
	{
		id = "Empty",
		label = "Empty",
		advice = "It fills when your generators make more power than you use.",
		colorHex = YELLOW,
		runs = false,
		level = "Warning",
	},
	{
		id = "Off",
		label = "Switched off",
		advice = "Switch it on in Menu, Systems.",
		colorHex = GREY,
		runs = false,
		level = "Fine",
	},
	{
		id = "Broken",
		label = "Broken",
		advice = "Mend it with a Repair Wrench, or repair everything from the menu.",
		colorHex = RED,
		runs = false,
		level = "Fault",
	},
	{
		id = "Flooded",
		label = "Under water",
		advice = "It starts again when the water is gone. A Sump Pump or a higher floor helps.",
		colorHex = BLUE,
		runs = false,
		level = "Fault",
	},
	{
		id = "Frozen",
		label = "Frozen",
		advice = "Shut a Blast Door or run a Space Heater to thaw it.",
		colorHex = BLUE,
		runs = false,
		level = "Fault",
	},
	{
		id = "Overheated",
		label = "Too hot",
		advice = "Build an Air Chiller, or switch off a machine that gives off heat.",
		colorHex = RED,
		runs = false,
		level = "Fault",
	},
	{
		id = "NoFuel",
		label = "No fuel",
		advice = "Add Scrap in Menu, Systems.",
		colorHex = YELLOW,
		runs = false,
		level = "Fault",
	},
	{
		id = "NoWater",
		label = "No water",
		advice = "Run a Water Purifier, or open Supplies in Menu, Systems.",
		colorHex = YELLOW,
		runs = false,
		level = "Fault",
	},
	{
		id = "Disconnected",
		label = "Not connected",
		advice = "Too far from power. Build Junction Boxes from here to a generator, 5 blocks apart.",
		colorHex = YELLOW,
		runs = false,
		level = "Fault",
	},
	{
		id = "Tripped",
		label = "Power cut",
		advice = "Lightning tripped the power. It comes back by itself. Fuse Boxes prevent it.",
		colorHex = YELLOW,
		runs = false,
		level = "Fault",
	},
	{
		id = "Overloaded",
		label = "Overloaded",
		advice = "Not enough power for everything. Add a generator or switch something off.",
		colorHex = RED,
		runs = false,
		level = "Fault",
	},
	{
		id = "NoPower",
		label = "No power",
		advice = "Nothing makes power. Build, repair or switch on a generator.",
		colorHex = RED,
		runs = false,
		level = "Fault",
	},
}

local byId: { [string]: Status } = {}
for _, status in list do
	byId[status.id] = status
end

return table.freeze({ list = list, byId = byId })
