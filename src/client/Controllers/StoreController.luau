--!strict
-- Connects the shop page to Roblox: live prices, the purchase window, and thanks once the server has
-- delivered. It only asks. What a player gets is decided by PurchaseService and EntitlementService.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local UiTheme = require(Shared.Config.UiTheme)
local Entitlements = require(Shared.Util.Entitlements)
local QuestRules = require(Shared.Util.QuestRules)
local StoreRules = require(Shared.Util.StoreRules)
local Boosts = require(script.Parent.Parent.Boosts)
local PlayerState = require(script.Parent.Parent.PlayerState)
local Shop = require(script.Parent.Parent.Pages.Shop)
local HudController = require(script.Parent.HudController)
local NetworkController = require(script.Parent.NetworkController)

type Offer = MonetizationConfig.Offer
type Price = { text: string?, forSale: boolean, at: number, asking: boolean }

local ROBUX = utf8.char(0xE002)
local PRICE_SECONDS = 300
local PRICE_RETRY_SECONDS = 20
local THANKS_SECONDS = 8
-- If Roblox never says that its window closed, the button comes back.
local PROMPT_SECONDS = 90

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

local StoreController = { Name = "StoreController" }

local prices: { [string]: Price } = {}
local promptedAt: { [string]: number } = {}
local deliveringSince: { [string]: number } = {}
local thankedAt: { [string]: number } = {}

local function isMock(): boolean
	return ReplicatedStorage:GetAttribute("MockPurchases") == true
end

local function isAvailable(offer: Offer): boolean
	return if isMock() then offer.comingSoon == nil else StoreRules.isAvailable(offer)
end

local function isOwned(offer: Offer): boolean
	return localPlayer:GetAttribute(`Pass_{offer.key}`) == true
end

local function problemOf(offer: Offer): string?
	local disaster = ReplicatedStorage:FindFirstChild("Disaster")
	return StoreRules.problem(offer, {
		phase = if disaster then disaster:GetAttribute("Phase") :: string else "Calm",
		saveState = localPlayer:GetAttribute("SaveState") :: string?,
		owned = isOwned(offer),
		extraQuests = localPlayer:GetAttribute("ExtraQuests") :: number? or 0,
		boostSeconds = if offer.reward then Boosts.secondsLeft(offer.reward.kind) else 0,
	})
end

-- Asks Roblox what this player would pay. The dashboard decides prices, never this project.
local function askPrice(offer: Offer)
	local price: Price = prices[offer.key]
		or { forSale = false, at = -math.huge, asking = false } :: Price
	prices[offer.key] = price
	local wait = if price.text then PRICE_SECONDS else PRICE_RETRY_SECONDS
	if price.asking or os.clock() - price.at < wait then
		return
	end
	price.asking = true
	task.spawn(function()
		local ok, info = pcall(function(): any
			return MarketplaceService:GetProductInfoAsync(
				offer.robloxId,
				if offer.kind == "GamePass" then Enum.InfoType.GamePass else Enum.InfoType.Product
			)
		end)
		price.asking = false
		price.at = os.clock()
		if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
			price.text = `{ROBUX} {PlayerState.commas(info.PriceInRobux)}`
			price.forSale = info.IsForSale == true
		elseif ok then
			price.text = nil
			price.forSale = false
		else
			warn(`[StoreController] no price for {offer.key}: {info}`)
		end
	end)
end

local function recent(times: { [string]: number }, key: string, seconds: number): boolean
	local at = times[key]
	return at ~= nil and os.clock() - at < seconds
end

-- Which quests a purchase would add right now, so that nobody pays for something they cannot see.
local function questNames(): string?
	local names = {}
	local ids = localPlayer:GetAttribute("NextExtraQuests")
	for _, id in if type(ids) == "string" then string.split(ids, ",") else {} do
		local quest = QuestRules.get(id)
		if quest then
			table.insert(names, quest.description)
		end
	end
	return if #names > 0 then `You would get: {table.concat(names, "; ")}` else nil
end

local function stateOf(offer: Offer): Shop.State
	local function state(
		status: string,
		statusColor: string,
		button: string,
		canBuy: boolean,
		note: string?
	): Shop.State
		return {
			status = status,
			statusColor = statusColor,
			button = button,
			canBuy = canBuy,
			note = note,
		}
	end
	if isOwned(offer) then
		return state("Owned", color.good, "Owned", false, "You own this. Thank you!")
	end
	if offer.comingSoon then
		return state("Coming later", color.muted, "Not on sale", false, offer.comingSoon)
	end
	if not isAvailable(offer) then
		return state("Not on sale", color.muted, "Not on sale", false, "This is not on sale yet")
	end
	if recent(thankedAt, offer.key, THANKS_SECONDS) then
		return state("Delivered", color.good, "Delivered", false, "It is yours. Thank you!")
	end
	if recent(deliveringSince, offer.key, PROMPT_SECONDS) then
		return state("On its way", color.warn, "On its way", false, "Paid. Waiting for delivery")
	end
	if recent(promptedAt, offer.key, PROMPT_SECONDS) then
		return state("Asking", color.muted, "One moment", false, nil)
	end

	local price = prices[offer.key]
	local label = if isMock() then "Test" elseif price then price.text else nil
	if not label then
		return state(
			if price and not price.asking then "No price" else "Loading",
			color.muted,
			if price and not price.asking then "Try again soon" else "Loading",
			false,
			nil
		)
	end
	if not isMock() and price and not price.forSale then
		return state("Not on sale", color.muted, "Not on sale", false, "This is not on sale now")
	end
	local problem = problemOf(offer)
	local seconds = if offer.reward then Boosts.secondsLeft(offer.reward.kind) else 0
	local note = if problem
		then `Not now: {problem}`
		elseif seconds > 0 then `{Boosts.clock(seconds)} left`
		elseif offer.reward and offer.reward.kind == "Quests" then questNames()
		elseif isMock() then "Pretend purchase for testing. No Robux are used"
		else nil
	return state(
		label,
		color.heading,
		if isMock() then "Buy (test)" else `Buy for {label}`,
		problem == nil,
		note
	)
end

local function buy(offer: Offer)
	if not stateOf(offer).canBuy then
		return
	end
	promptedAt[offer.key] = os.clock()
	if isMock() then
		deliveringSince[offer.key] = os.clock()
		NetworkController.send("MockPurchase", offer.key)
	elseif offer.kind == "GamePass" then
		MarketplaceService:PromptGamePassPurchase(localPlayer, offer.robloxId)
	else
		MarketplaceService:PromptProductPurchase(localPlayer, offer.robloxId)
	end
end

-- The window closed. That only changes what the button says: the server waits for Roblox itself.
local function onClosed(kind: string, robloxId: number, wasPurchased: boolean)
	for _, offer in MonetizationConfig.offers do
		if offer.kind == kind and offer.robloxId == robloxId and robloxId > 0 then
			promptedAt[offer.key] = nil
			-- The delivery may have been quicker than this message.
			if wasPurchased and not recent(thankedAt, offer.key, THANKS_SECONDS) then
				deliveringSince[offer.key] = os.clock()
			end
		end
	end
end

local function onResult(key: string, delivered: boolean)
	local offer = Entitlements.offer(key)
	if not offer then
		return
	end
	promptedAt[key] = nil
	if delivered then
		deliveringSince[key] = nil
		thankedAt[key] = os.clock()
		HudController.say(`Thank you! {offer.displayName} is yours`, "Good", 6)
	else
		deliveringSince[key] = os.clock()
		HudController.say(
			`{offer.displayName} is not confirmed yet. It is kept safe and arrives by itself`,
			"Bad",
			8
		)
	end
end

function StoreController.Init()
	Shop.connect({
		stateOf = stateOf,
		buy = buy,
		opened = function()
			if isMock() then
				return
			end
			for _, offer in MonetizationConfig.offers do
				if isAvailable(offer) and not isOwned(offer) then
					askPrice(offer)
				end
			end
		end,
	})
end

function StoreController.Start()
	NetworkController.listen("PurchaseResult", onResult)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, wasPurchased: boolean)
			if player == localPlayer then
				onClosed("GamePass", passId, wasPurchased)
			end
		end
	)
	MarketplaceService.PromptProductPurchaseFinished:Connect(
		function(userId: number, productId: number, wasPurchased: boolean)
			if userId == localPlayer.UserId then
				onClosed("DeveloperProduct", productId, wasPurchased)
			end
		end
	)
	task.spawn(function()
		while true do
			local own =
				math.max(Boosts.secondsLeft("DigBoost"), Boosts.secondsLeft("ResourceBoost"))
			local longest = math.max(own, Boosts.serverLeft())
			HudController.setBoost(if longest > 0 then `Boost {Boosts.clock(longest)}` else nil)
			task.wait(1)
		end
	end)
end

return StoreController
