--!strict
-- What Roblox allows for each player, which depends on where they live and how old they are. Materials can be
-- bought, with Robux and with cash that can be bought, so only players with IsPaidItemTradingAllowed may
-- trade them. Until Roblox has answered, the answer is no.
--
-- Clients read CanTrade on their Player. It says nothing about the reason, because that is private.

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")

local Policy = require(script.Parent.Parent.Monetization.Policy)

local RETRY_SECONDS = 30

local EligibilityService = { Name = "EligibilityService" }

local mayTrade: { [Player]: boolean } = {}

local function ask(player: Player): any
	return PolicyService:GetPolicyInfoForPlayerAsync(player)
end

function EligibilityService.canTrade(player: Player): boolean
	return mayTrade[player] == true
end

local function set(player: Player, allowed: boolean)
	mayTrade[player] = allowed
	player:SetAttribute("CanTrade", allowed)
end

-- Asks again. Returns whether Roblox answered. Yields.
function EligibilityService.refresh(player: Player): boolean
	local ok, info = pcall(ask, player)
	if player.Parent ~= Players then
		return true
	end
	if not ok then
		warn(`[EligibilityService] no policy for {player.Name}: {info}`)
	end
	set(player, ok and Policy.allowsTrading(info))
	return ok
end

-- For the Studio tests: asks this instead of Roblox. Nothing outside Studio can change the answer.
function EligibilityService.pretend(answer: (player: Player) -> any)
	assert(RunService:IsStudio(), "only in Studio")
	ask = answer
end

function EligibilityService.Start()
	local function watch(player: Player)
		set(player, false)
		while player.Parent == Players and not EligibilityService.refresh(player) do
			task.wait(RETRY_SECONDS)
		end
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player: Player)
		mayTrade[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return EligibilityService
