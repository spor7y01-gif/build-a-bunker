--!strict
-- How long each boost still runs, from the attributes that BoostService sets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared.Config.MonetizationConfig)

local localPlayer = Players.LocalPlayer

local Boosts = {}

local function left(endsAt: any): number
	return if type(endsAt) == "number"
		then math.max(0, endsAt - Workspace:GetServerTimeNow())
		else 0
end

-- `kind` is one from MonetizationConfig. The server-wide one counts what the player has waiting too.
function Boosts.secondsLeft(kind: string): number
	if kind == "DigBoost" then
		return left(localPlayer:GetAttribute("BoostEndsAt_Dig"))
	elseif kind == "ResourceBoost" then
		return left(localPlayer:GetAttribute("BoostEndsAt_Resource"))
	elseif kind == "ServerBoost" then
		local waiting = localPlayer:GetAttribute("BoostWaiting")
		return Boosts.serverLeft() + (if type(waiting) == "number" then waiting else 0)
	end
	return 0
end

function Boosts.serverLeft(): number
	return left(ReplicatedStorage:GetAttribute("ServerBoostEndsAt"))
end

-- How many times faster than usual a player swings a digging tool.
function Boosts.digSpeed(player: Player?): number
	local boosted = player ~= nil and left(player:GetAttribute("BoostEndsAt_Dig")) > 0
	return if boosted then MonetizationConfig.digSpeed else 1
end

-- 1799 as 29:59.
function Boosts.clock(seconds: number): string
	local whole = math.ceil(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

return Boosts
