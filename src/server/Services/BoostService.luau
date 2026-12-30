--!strict
-- Temporary boosts. The seconds left are in the player's save and only run while they are in the game.
-- Clients see BoostEndsAt_Dig and BoostEndsAt_Resource on their Player, in server time, BoostWaiting for
-- the seconds of server-wide boost still to come, and ServerBoostEndsAt and ServerBoostBy on
-- ReplicatedStorage.
--
-- Boosts never change what is found or how likely it is.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local NetworkService = require(script.Parent.NetworkService)
local WalletService = require(script.Parent.WalletService)

export type Boost = "Dig" | "Resource" | "Server"

local TICK_SECONDS = 1

local BoostService = { Name = "BoostService" }

type Entry = { data: PlayerSchema.PlayerData, own: number, shared: number }

local open: { [Player]: Entry } = {}
-- Whose server-wide boost is running. Others wait, so that nobody's is wasted.
local host: Player? = nil

local function left(player: Player?, boost: Boost): number
	local entry = if player then open[player] else nil
	return if entry then entry.data.boosts[boost] or 0 else 0
end

local function publish(player: Player)
	local now = Workspace:GetServerTimeNow()
	for _, boost in { "Dig", "Resource" } :: { Boost } do
		local seconds = left(player, boost)
		player:SetAttribute(`BoostEndsAt_{boost}`, if seconds > 0 then now + seconds else nil)
	end
	local waiting = if player == host then 0 else left(player, "Server")
	player:SetAttribute("BoostWaiting", if waiting > 0 then waiting else nil)
end

local function publishHost()
	local seconds = left(host, "Server")
	ReplicatedStorage:SetAttribute(
		"ServerBoostEndsAt",
		if seconds > 0 then Workspace:GetServerTimeNow() + seconds else nil
	)
	ReplicatedStorage:SetAttribute(
		"ServerBoostBy",
		if host and seconds > 0 then host.DisplayName else nil
	)
end

local function chooseHost()
	if left(host, "Server") > 0 then
		return
	end
	host = nil
	for _, player in Players:GetPlayers() do
		if left(player, "Server") > 0 then
			host = player
			publish(player)
			for other in open do
				NetworkService.notify(
					other,
					"Good",
					`{player.DisplayName} started a resource boost for everyone here!`
				)
			end
			break
		end
	end
	publishHost()
end

-- SessionService calls these when the player's data arrives and before it goes.
function BoostService.open(player: Player, data: PlayerSchema.PlayerData)
	open[player] = { data = data, own = 0, shared = 0 }
	publish(player)
	chooseHost()
end

function BoostService.close(player: Player)
	open[player] = nil
	chooseHost()
end

-- Adds time that was paid for. Does not yield. Returns false when the player's data is not here.
function BoostService.add(player: Player, boost: Boost, seconds: number): boolean
	local entry = open[player]
	if not entry then
		return false
	end
	entry.data.boosts[boost] = left(player, boost) + seconds
	publish(player)
	if player == host then
		publishHost()
	else
		chooseHost()
	end
	return true
end

function BoostService.digSpeed(player: Player): number
	return if left(player, "Dig") > 0 then MonetizationConfig.digSpeed else 1
end

-- Gives a player a piece they picked up, and a second one when a boost says so. Returns false when there
-- is no room for the first. A second one that does not fit is not lost: the next piece counts twice.
function BoostService.collect(player: Player, materialId: string): boolean
	if not WalletService.collect(player, materialId) then
		return false
	end
	local entry = open[player]
	if entry and left(player, "Resource") > 0 then
		local count, bonus = StoreRules.countPiece(entry.own)
		if not bonus or WalletService.collect(player, materialId) then
			entry.own = count
		end
	end
	if entry and left(host, "Server") > 0 then
		local count, bonus = StoreRules.countPiece(entry.shared)
		if not bonus or WalletService.collect(player, materialId) then
			entry.shared = count
		end
	end
	return true
end

function BoostService.Start()
	task.spawn(function()
		while true do
			local passed = task.wait(TICK_SECONDS)
			for player, entry in open do
				local boosts = entry.data.boosts
				for _, boost in { "Dig", "Resource", "Server" } :: { Boost } do
					local before = boosts[boost]
					if before and (boost ~= "Server" or player == host) then
						local after = before - passed
						boosts[boost] = if after > 0 then after else nil
						if after <= 0 then
							publish(player)
							if boost ~= "Server" then
								NetworkService.notify(player, "Good", "Your boost has run out")
							end
						end
					end
				end
			end
			if host and left(host, "Server") <= 0 then
				chooseHost()
			end
		end
	end)
end

return BoostService
