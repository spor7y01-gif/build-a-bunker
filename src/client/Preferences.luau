--!strict
-- The player's settings, as the client uses them. A change shows at once, and the server saves it.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SettingsCatalog = require(Shared.Config.SettingsCatalog)
local SettingsRules = require(Shared.Util.SettingsRules)
local NetworkController = require(script.Parent.Controllers.NetworkController)

local localPlayer = Players.LocalPlayer

local Preferences = {}

function Preferences.get(id: string): SettingsCatalog.Value
	local value = localPlayer:GetAttribute(`Setting_{id}`)
	if SettingsRules.isValid(id, value) then
		return value :: any
	end
	return (SettingsRules.get(id) :: SettingsCatalog.Setting).default
end

function Preferences.isOn(id: string): boolean
	return Preferences.get(id) == true
end

function Preferences.number(id: string): number
	local value = Preferences.get(id)
	return if type(value) == "number" then value else 1
end

function Preferences.set(id: string, value: SettingsCatalog.Value)
	localPlayer:SetAttribute(`Setting_{id}`, value)
	NetworkController.send("SetSetting", id, value)
end

-- Runs now, and again whenever the setting changes.
function Preferences.follow(id: string, run: () -> ())
	localPlayer:GetAttributeChangedSignal(`Setting_{id}`):Connect(run)
	run()
end

-- Some players ask their whole device for less motion, and that counts too.
function Preferences.allowsMotion(): boolean
	return not GuiService.ReducedMotionEnabled and not Preferences.isOn("ReduceMotion")
end

return Preferences
