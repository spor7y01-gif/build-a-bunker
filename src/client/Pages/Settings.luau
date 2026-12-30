--!strict
-- The player's settings from SettingsCatalog, and the controls of the device in use.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SettingsCatalog = require(Shared.Config.SettingsCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local DeviceController = require(script.Parent.Parent.Controllers.DeviceController)
local Preferences = require(script.Parent.Parent.Preferences)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

type Control = { action: string, KeyboardAndMouse: string, Gamepad: string, Touch: string }

-- The keys themselves are bound in the controllers. Change both together.
local CONTROLS: { Control } = {
	{
		action = "Dig, or use a tool",
		KeyboardAndMouse = "Hold the left mouse button",
		Gamepad = "Hold R2",
		Touch = "Tap rock, or hold Dig",
	},
	{
		action = "Build mode",
		KeyboardAndMouse = "B",
		Gamepad = "D-pad up",
		Touch = "The Build button",
	},
	{
		action = "Place or select",
		KeyboardAndMouse = "Left mouse button",
		Gamepad = "R2",
		Touch = "Place or Select",
	},
	{ action = "Turn", KeyboardAndMouse = "R", Gamepad = "R1", Touch = "Turn" },
	{ action = "Stop", KeyboardAndMouse = "Q", Gamepad = "B", Touch = "Stop" },
	{ action = "Undo building", KeyboardAndMouse = "Z", Gamepad = "X", Touch = "Undo" },
	{
		action = "Build catalog",
		KeyboardAndMouse = "Tab, or the mouse",
		Gamepad = "Y",
		Touch = "Items",
	},
	{
		action = "Doors, shops and signs",
		KeyboardAndMouse = "E",
		Gamepad = "X",
		Touch = "Tap the prompt",
	},
	{
		action = "This menu",
		KeyboardAndMouse = "M",
		Gamepad = "D-pad down",
		Touch = "The Menu button",
	},
	{
		action = "Next and last page",
		KeyboardAndMouse = "Click the list",
		Gamepad = "R1 and L1",
		Touch = "Tap the list",
	},
}
local DEVICE_NAMES: { [string]: string } =
	{ KeyboardAndMouse = "keyboard and mouse", Gamepad = "gamepad", Touch = "touch" }

local color = UiTheme.color

local function labelOf(setting: SettingsCatalog.Setting): string
	local value = Preferences.get(setting.id)
	for _, choice in setting.choices or {} do
		if choice.value == value then
			return choice.label
		end
	end
	return if value == true then "On" else "Off"
end

local function nextValue(setting: SettingsCatalog.Setting): SettingsCatalog.Value
	local value = Preferences.get(setting.id)
	local choices = setting.choices
	if not choices then
		return not value
	end
	for index, choice in choices do
		if choice.value == value then
			return choices[index % #choices + 1].value
		end
	end
	return setting.default
end

return function(tab: MenuPanel.Tab): () -> ()
	local rows: { [string]: MenuPanel.Row } = {}
	local update: () -> ()
	tab.heading("Settings are saved with your bunker")
	for _, setting in SettingsCatalog do
		rows[setting.id] = tab.row(setting.id, nil, {
			{
				name = "Change",
				colorHex = color.positive,
				press = function()
					Preferences.set(setting.id, nextValue(setting))
					update()
				end,
			},
		})
	end
	local reset = tab.row("Reset", nil, {
		{
			name = "Reset",
			colorHex = color.neutral,
			press = function()
				for _, setting in SettingsCatalog do
					if Preferences.get(setting.id) ~= setting.default then
						Preferences.set(setting.id, setting.default)
					end
				end
				update()
			end,
		},
	})
	local controls = tab.heading("")
	local controlRows: { MenuPanel.Row } = {}
	for index in CONTROLS do
		controlRows[index] = tab.row(`Control{index}`, nil, {})
	end

	update = function()
		for _, setting in SettingsCatalog do
			local row = rows[setting.id]
			row.setText(setting.displayName, setting.description)
			local value = Preferences.get(setting.id)
			local off = value == false or value == 0
			row.setButton(
				"Change",
				labelOf(setting),
				true,
				if off then color.neutral else color.positive
			)
		end
		reset.setText("Back to normal", "Puts every setting back to what it was at first.")
		reset.setButton("Reset", "Reset", true)
		local device = DeviceController.current()
		controls.Text = `Controls for {DEVICE_NAMES[device]}`
		for index, control in CONTROLS do
			controlRows[index].setText(control.action, (control :: any)[device])
		end
	end
	return update
end
