--!strict
-- Tracks which players have a running client. Player data loading joins this service in Phase 1.

local Players = game:GetService("Players")

local NetworkService = require(script.Parent.NetworkService)

local SessionService = { Name = "SessionService" }

local ready: { [Player]: boolean } = {}

function SessionService.isReady(player: Player): boolean
	return ready[player] == true
end

function SessionService.Init()
	NetworkService.bind("ClientReady", function(player: Player)
		ready[player] = true
		print(`[SessionService] {player.Name} is ready`)
	end)
end

function SessionService.Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		ready[player] = nil
	end)
end

return SessionService
