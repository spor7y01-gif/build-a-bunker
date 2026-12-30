--!strict
-- What a player can change about how the game looks, sounds and moves. The choices are saved, so an id is
-- permanent once released. None of them changes the rules of the game. Two concern the server: whether
-- others may ask to trade, and whether Telemetry may count what this player does.

export type Value = boolean | number
export type Choice = { value: number, label: string }
export type Setting = {
	id: string,
	displayName: string,
	description: string,
	default: Value,
	choices: { Choice }?, -- Nil is a switch that is on or off.
}

local settings: { Setting } = {
	{
		id = "TextSize",
		displayName = "Size of text and menus",
		description = "Very small screens limit how large it can be.",
		default = 1,
		choices = {
			{ value = 0.9, label = "Small" },
			{ value = 1, label = "Normal" },
			{ value = 1.15, label = "Large" },
			{ value = 1.3, label = "Largest" },
		},
	},
	{
		id = "SolidPanels",
		displayName = "Solid panels",
		description = "Nothing shows through panels, and they get a bright edge.",
		default = false,
	},
	{
		id = "EffectsVolume",
		displayName = "Sound effects",
		description = "Machines, weather and the siren.",
		default = 1,
		choices = {
			{ value = 0, label = "Off" },
			{ value = 0.25, label = "25%" },
			{ value = 0.5, label = "50%" },
			{ value = 0.75, label = "75%" },
			{ value = 1, label = "100%" },
		},
	},
	{
		id = "CameraShake",
		displayName = "Camera shake",
		description = "In earthquakes and near impacts.",
		default = true,
	},
	{
		id = "ReduceMotion",
		displayName = "Less motion",
		description = "Menus appear without moving, and the camera does not shake.",
		default = false,
	},
	{
		id = "ShowTips",
		displayName = "Show the next goal",
		description = "The card with your next step. You earn its reward either way.",
		default = true,
	},
	{
		id = "ShowMeters",
		displayName = "Show bunker meters",
		description = "Power, air and problems, while you are in a bunker.",
		default = true,
	},
	{
		id = "TradeRequests",
		displayName = "Requests from players",
		description = "Whether others may ask you to trade, or offer you a blueprint.",
		default = true,
	},
	{
		id = "ShareStatistics",
		displayName = "Share game statistics",
		description = "Helps us see which parts of the game work. It never includes your name or chat.",
		default = true,
	},
}

return settings
