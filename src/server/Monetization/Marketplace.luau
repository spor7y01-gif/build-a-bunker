--!strict
-- The one place on the server that talks to MarketplaceService. In Studio it can be replaced by a
-- pretend shop, so that every purchase can be tried without Robux and before any product exists.
--
-- The pretend shop needs both Roblox Studio and the MockPurchases attribute on ServerStorage set to true.
-- A real server never has the first, so it can never use it.

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local Entitlements = require(ReplicatedStorage.Shared.Util.Entitlements)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)

type Offer = MonetizationConfig.Offer

export type Receipt = { PurchaseId: string, PlayerId: number, ProductId: number }
-- Returns whether the purchase is finished. Anything else makes Roblox send the receipt again.
export type ReceiptHandler = (receipt: Receipt, offer: Offer) -> boolean

local MOCK_ATTRIBUTE = "MockPurchases"

local Marketplace = {}

local receiptHandler: ReceiptHandler? = nil
local mockPasses: { [number]: { [string]: boolean } } = {}
-- Receipts the pretend shop has not had confirmed.
local mockPending: { { receipt: Receipt, offer: Offer } } = {}

function Marketplace.isMock(): boolean
	return RunService:IsStudio() and ServerStorage:GetAttribute(MOCK_ATTRIBUTE) == true
end

-- Whether a player owns a pass. Yields, and errors when Roblox does not answer.
function Marketplace.ownsPass(player: Player, offer: Offer): boolean
	if Marketplace.isMock() then
		local passes = mockPasses[player.UserId]
		return passes ~= nil and passes[offer.key] == true
	end
	if not StoreRules.isAvailable(offer) then
		return false
	end
	return MarketplaceService:UserOwnsGamePassAsync(player.UserId, offer.robloxId)
end

-- Tells `listener` about each pass that a player finished buying in the game. That is a reason to ask
-- again, and never proof.
function Marketplace.onPassPrompt(listener: (player: Player, offer: Offer) -> ())
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, wasPurchased: boolean)
			for _, offer in MonetizationConfig.offers do
				if wasPurchased and offer.kind == "GamePass" and offer.robloxId == passId then
					listener(player, offer)
				end
			end
		end
	)
end

local function productOffer(productId: number): Offer?
	for _, offer in MonetizationConfig.offers do
		if offer.kind == "DeveloperProduct" and offer.robloxId == productId and productId > 0 then
			return offer
		end
	end
	return nil
end

local function settle(receipt: Receipt, offer: Offer): boolean
	local handler = receiptHandler
	if not handler then
		return false
	end
	local ok, result = pcall(handler, receipt, offer)
	if not ok then
		warn(`[Marketplace] receipt {receipt.PurchaseId} for {offer.key} failed: {result}`)
	end
	return ok and result == true
end

-- Sets the game's only receipt handler. Call it once, before anybody can join.
function Marketplace.bindReceipts(handler: ReceiptHandler)
	assert(not receiptHandler, "receipts already have a handler")
	receiptHandler = handler
	MarketplaceService.ProcessReceipt = function(info: any): Enum.ProductPurchaseDecision
		local offer = productOffer(info.ProductId)
		if not offer then
			-- Never confirmed, so that nobody pays for something this version does not know.
			warn(`[Marketplace] product {info.ProductId} is not in MonetizationConfig`)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		return if settle(info, offer)
			then Enum.ProductPurchaseDecision.PurchaseGranted
			else Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

-- The pretend shop. Everything below does nothing outside Studio.

-- Delivers a receipt as Roblox would, and keeps it for `redeliver` if it was not confirmed.
function Marketplace.mockReceipt(userId: number, key: string, purchaseId: string?): boolean
	local offer = Entitlements.offer(key)
	if not Marketplace.isMock() or not offer or not offer.reward then
		return false
	end
	local receipt: Receipt = {
		PurchaseId = purchaseId or `mock-{HttpService:GenerateGUID(false)}`,
		PlayerId = userId,
		ProductId = offer.robloxId,
	}
	local confirmed = settle(receipt, offer)
	if not confirmed then
		table.insert(mockPending, { receipt = receipt, offer = offer })
	end
	return confirmed
end

-- Sends a player's open receipts again, as Roblox does when they join or buy something else.
function Marketplace.mockRedeliver(userId: number): number
	local confirmed = 0
	if Marketplace.isMock() then
		for _, entry in table.clone(mockPending) do
			if entry.receipt.PlayerId == userId and settle(entry.receipt, entry.offer) then
				confirmed += 1
				local index = table.find(mockPending, entry)
				if index then
					table.remove(mockPending, index)
				end
			end
		end
	end
	return confirmed
end

function Marketplace.mockSetPass(userId: number, key: string, owned: boolean)
	if Marketplace.isMock() then
		local passes = mockPasses[userId] or {}
		mockPasses[userId] = passes
		passes[key] = owned
	end
end

-- Lets clients show that purchases are pretend.
function Marketplace.publish()
	local function update()
		ReplicatedStorage:SetAttribute("MockPurchases", if Marketplace.isMock() then true else nil)
	end
	update()
	ServerStorage:GetAttributeChangedSignal(MOCK_ATTRIBUTE):Connect(update)
end

return Marketplace
