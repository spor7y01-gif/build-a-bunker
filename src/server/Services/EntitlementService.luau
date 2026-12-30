--!strict
-- Which game passes each player owns, and what that gives them. It asks Roblox when they join, after a
-- purchase and every few minutes, and never saves the answer: a pass can be a free trial that ends.
-- Clients see Pass_<key> and BunkerSlots attributes on their Player.
--
-- When Roblox does not answer, a player keeps what was known, which at first is nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local Entitlements = require(ReplicatedStorage.Shared.Util.Entitlements)
local Marketplace = require(script.Parent.Parent.Monetization.Marketplace)

type Known = {
	owned: { [string]: boolean },
	sum: Entitlements.Entitlements,
	asked: boolean, -- Whether the first round of questions is over.
}

local RETRY_SECONDS = 15
-- After a purchase, Roblox may need a moment before it says yes.
local PURCHASE_ATTEMPTS = 6
local PURCHASE_WAIT_SECONDS = 2

local EntitlementService = { Name = "EntitlementService" }

local NOTHING = Entitlements.sum({})
local known: { [Player]: Known } = {}
local listeners: { (player: Player) -> () } = {}

-- What the player's passes add up to right now.
function EntitlementService.get(player: Player): Entitlements.Entitlements
	local entry = known[player]
	return if entry then entry.sum else NOTHING
end

-- Calls `listener` whenever what a player is entitled to changes.
function EntitlementService.onChanged(listener: (player: Player) -> ())
	table.insert(listeners, listener)
end

-- Asks about every pass at once. Returns whether all questions were answered. Yields.
function EntitlementService.refresh(player: Player): boolean
	local entry = known[player]
	if not entry then
		return false
	end
	local waiting, failed = 0, false
	local answers: { [string]: boolean } = {}
	for _, offer in MonetizationConfig.offers do
		if offer.kind ~= "GamePass" then
			continue
		end
		waiting += 1
		task.spawn(function()
			local ok, owns = pcall(Marketplace.ownsPass, player, offer)
			if ok then
				answers[offer.key] = owns == true
			else
				failed = true
				warn(`[EntitlementService] could not check {offer.key} of {player.Name}: {owns}`)
			end
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait()
	end
	if known[player] ~= entry then
		return false -- Left meanwhile.
	end
	local changed = false
	for key, owns in answers do
		if owns ~= (entry.owned[key] == true) then
			entry.owned[key] = if owns then true else nil
			player:SetAttribute(`Pass_{key}`, if owns then true else nil)
			changed = true
		end
	end
	entry.asked = true
	if changed then
		entry.sum = Entitlements.sum(entry.owned)
		player:SetAttribute("BunkerSlots", entry.sum.bunkerSlots)
		for _, listener in listeners do
			task.spawn(listener, player)
		end
	end
	return not failed
end

-- Waits until the first answers are in, or the time is up. Joining goes on either way.
function EntitlementService.waitForFirst(player: Player, seconds: number)
	local deadline = os.clock() + seconds
	-- This may be called before `watch` has seen the player.
	while player.Parent and os.clock() < deadline do
		local entry = known[player]
		if entry and entry.asked then
			return
		end
		task.wait(0.1)
	end
end

-- After a purchase. Returns whether the player really owns the pass now. Yields.
function EntitlementService.confirm(player: Player, key: string): boolean
	for attempt = 1, PURCHASE_ATTEMPTS do
		EntitlementService.refresh(player)
		local entry = known[player]
		if not entry then
			return false
		end
		if entry.owned[key] then
			return true
		end
		if attempt < PURCHASE_ATTEMPTS then
			task.wait(PURCHASE_WAIT_SECONDS)
		end
	end
	return false
end

function EntitlementService.Start()
	local function watch(player: Player)
		if known[player] then
			return
		end
		local entry: Known = { owned = {}, sum = NOTHING, asked = false }
		known[player] = entry
		player:SetAttribute("BunkerSlots", 1)
		while known[player] == entry do
			local answered = EntitlementService.refresh(player)
			task.wait(if answered then MonetizationConfig.passCheckSeconds else RETRY_SECONDS)
		end
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player: Player)
		known[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return EntitlementService
