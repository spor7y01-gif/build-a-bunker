--!strict
-- Spawns and respawns characters. Automatic spawning is off, so nobody appears before their plot and
-- the ground under it exist.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local PlotService = require(script.Parent.PlotService)

local STREAM_TIMEOUT_SECONDS = 5

local SpawnService = { Name = "SpawnService" }

local function inServer(player: Player): boolean
	return player.Parent == Players
end

local function spawnCharacter(player: Player)
	local pad = PlotService.getSpawn(player)
	player.RespawnLocation = pad
	-- Sends the ground near the pad first. Spawning goes ahead even if this fails.
	pcall(function()
		player:RequestStreamAroundAsync(pad.Position, STREAM_TIMEOUT_SECONDS)
	end)
	if inServer(player) then
		player:LoadCharacterAsync()
	end
end

-- Yields until the character has died or been removed, for example by falling out of the world.
local function waitForDeath(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	while
		inServer(player)
		and character
		and humanoid
		and player.Character == character
		and character.Parent
		and humanoid.Health > 0
	do
		task.wait(0.25)
	end
end

-- Takes a player who is already in the world to their spawn, after it moved. Yields.
function SpawnService.sendHome(player: Player)
	local pad = PlotService.getSpawn(player)
	player.RespawnLocation = pad
	pcall(function()
		player:RequestStreamAroundAsync(pad.Position, STREAM_TIMEOUT_SECONDS)
	end)
	local character = player.Character
	if character and character.PrimaryPart and inServer(player) then
		character:PivotTo(pad.CFrame * CFrame.new(0, 4, 0))
	end
end

-- Keeps the player spawned until they leave. Does not yield.
function SpawnService.begin(player: Player)
	task.spawn(function()
		-- Becomes Connected once loading, and any ad shown before it, is over.
		while inServer(player) and player.Presence ~= Enum.PlayerPresence.Connected do
			task.wait(0.1)
		end
		while inServer(player) do
			local ok, message = pcall(spawnCharacter, player)
			if not ok then
				warn(`[SpawnService] could not spawn {player.Name}: {message}`)
			end
			waitForDeath(player)
			task.wait(WorldConfig.respawnSeconds)
		end
	end)
end

return SpawnService
