--!strict
-- Runs each player's visit from join to leave, in a fixed order. Player data lives here. It is made
-- fresh on each join until saving is added in Phase 3.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildConfig = require(ReplicatedStorage.Shared.Config.BuildConfig)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local SpawnService = require(script.Parent.SpawnService)
local WalletService = require(script.Parent.WalletService)

local MAX_SEED = 2 ^ 31 - 1

local SessionService = { Name = "SessionService" }

local ready: { [Player]: boolean } = {}
local data: { [Player]: PlayerSchema.PlayerData } = {}

function SessionService.isReady(player: Player): boolean
	return ready[player] == true
end

function SessionService.getData(player: Player): PlayerSchema.PlayerData?
	return data[player]
end

local function onJoin(player: Player)
	if data[player] then
		return
	end
	local playerData = PlayerSchema.newPlayer(
		if RunService:IsStudio() then BuildConfig.studioStartingCash else GameConfig.startingCash,
		GameConfig.startingToolId,
		math.random(MAX_SEED)
	)
	data[player] = playerData
	WalletService.open(player, playerData)
	if not PlotService.assign(player, playerData.bunkers[1]) then
		warn(`[SessionService] {player.Name} has no plot and joined as a visitor`)
	end
	SpawnService.begin(player)
end

local function onLeave(player: Player)
	PlotService.release(player)
	WalletService.close(player)
	data[player] = nil
	ready[player] = nil
end

function SessionService.Init()
	NetworkService.bind("ClientReady", function(player: Player)
		ready[player] = true
		print(`[SessionService] {player.Name} is ready`)
	end)
end

function SessionService.Start()
	Players.PlayerAdded:Connect(onJoin)
	Players.PlayerRemoving:Connect(onLeave)
	for _, player in Players:GetPlayers() do
		onJoin(player)
	end
end

return SessionService
