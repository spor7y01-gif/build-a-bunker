--!strict
-- Keeps what a player chose in the settings menu. Their client reads it as Setting_<id> attributes on
-- their Player. TradeService and Telemetry read theirs there too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsCatalog = require(ReplicatedStorage.Shared.Config.SettingsCatalog)
local SettingsRules = require(ReplicatedStorage.Shared.Util.SettingsRules)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local NetworkService = require(script.Parent.NetworkService)

local SettingsService = { Name = "SettingsService" }

local open: { [Player]: PlayerSchema.PlayerData } = {}

-- SessionService calls these when the player's data arrives and before it goes.
function SettingsService.open(player: Player, data: PlayerSchema.PlayerData)
	open[player] = data
	for _, setting in SettingsCatalog do
		player:SetAttribute(`Setting_{setting.id}`, SettingsRules.read(data.settings, setting.id))
	end
end

function SettingsService.close(player: Player)
	open[player] = nil
end

function SettingsService.Init()
	-- RemoteDefinitions has checked that the setting exists and allows this value.
	NetworkService.bind("SetSetting", function(player: Player, id: string, value: boolean | number)
		local data = open[player]
		if data then
			data.settings[id] = value
			player:SetAttribute(`Setting_{id}`, value)
		end
	end)
end

return SettingsService
