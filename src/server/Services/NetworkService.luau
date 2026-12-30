--!strict
-- The only place that creates remotes and listens to clients. Other services call `bind`, so every
-- message passes the same rate limit and argument check before any game code sees it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RateLimiter = require(ReplicatedStorage.Shared.Util.RateLimiter)
local RemoteDefinitions = require(ReplicatedStorage.Shared.Net.RemoteDefinitions)

type Handler = (player: Player, ...any) -> ()

local NetworkService = { Name = "NetworkService" }

local handlers: { [string]: Handler } = {}
local limiters: { [string]: RateLimiter.RateLimiter } = {}

-- The messages that go the other way, for things that happen once. Anything lasting is sent as
-- attributes instead, so that late arrivals see it too.
local outgoing: { [string]: RemoteEvent } = {}
for _, name in
	{
		"Notice", -- A short line for the player to read.
		"DisasterEffect", -- Something to show, such as a lightning strike.
		"DisasterResult", -- How the disaster went for this player.
		"PurchaseResult", -- An offer, and whether it has been delivered.
		"SocialRequest", -- Another player asks something. See RequestService.
		"TradeState", -- Both sides of the player's trade, or nil when it is over.
		"ContestResult", -- Who won.
		"Board", -- A leaderboard the client asked for.
	}
do
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	outgoing[name] = remote
end

-- `kind` picks the color and sound on the client.
function NetworkService.notify(player: Player, kind: "Good" | "Bad", message: string)
	NetworkService.tell(player, "Notice", kind, message)
end

function NetworkService.tell(player: Player, name: string, ...: any)
	if player.Parent then
		outgoing[name]:FireClient(player, ...)
	end
end

function NetworkService.tellAll(name: string, ...: any)
	outgoing[name]:FireAllClients(...)
end

-- Call this from another service's Init. Each remote has exactly one handler.
function NetworkService.bind(name: string, handler: Handler)
	assert(RemoteDefinitions[name], `"{name}" is not in RemoteDefinitions`)
	assert(not handlers[name], `"{name}" already has a handler`)
	handlers[name] = handler
end

function NetworkService.Start()
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"

	for name, definition in RemoteDefinitions do
		local limiter = RateLimiter.new(definition.burst, definition.perSecond)
		limiters[name] = limiter

		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.OnServerEvent:Connect(function(player: Player, ...: any)
			if not limiter.tryConsume(player, os.clock()) or not definition.validate(...) then
				return
			end
			local handler = handlers[name]
			if handler then
				handler(player, ...)
			end
		end)
		remote.Parent = folder

		if not handlers[name] then
			warn(`[NetworkService] "{name}" has no handler`)
		end
	end

	for _, remote in outgoing do
		remote.Parent = folder
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		for _, limiter in limiters do
			limiter.forget(player)
		end
	end)

	-- Parented last, so a client never sees a partial set of remotes.
	folder.Parent = ReplicatedStorage
end

return NetworkService
