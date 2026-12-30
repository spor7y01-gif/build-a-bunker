--!strict
-- Turns purchases into what was bought. Developer products arrive as receipts and follow the rules in
-- Data/Receipts. Game passes give nothing here: EntitlementService asks Roblox who owns them.
--
-- Nothing a client says, and no closed purchase window, ever gives anything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local Entitlements = require(ReplicatedStorage.Shared.Util.Entitlements)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local Receipts = require(script.Parent.Parent.Data.Receipts)
local Marketplace = require(script.Parent.Parent.Monetization.Marketplace)
local BoostService = require(script.Parent.BoostService)
local EntitlementService = require(script.Parent.EntitlementService)
local NetworkService = require(script.Parent.NetworkService)
local SessionService = require(script.Parent.SessionService)
local WalletService = require(script.Parent.WalletService)

type Offer = MonetizationConfig.Offer
type Reward = MonetizationConfig.Reward

-- Receipts whose buyer has been told that the delivery takes longer, until it arrives.
local announced: { [string]: boolean } = {}

-- Puts a reward into the player's data. It must not yield, and returns false when it could not.
export type Giver = (player: Player, reward: Reward) -> boolean

local PurchaseService = { Name = "PurchaseService" }

local givers: { [string]: Giver } = {
	Cash = function(player: Player, reward: Reward): boolean
		return WalletService.grant(player, { cash = reward.amount, materials = {} })
	end,
	Materials = function(player: Player, reward: Reward): boolean
		return WalletService.grant(player, { cash = 0, materials = reward.materials or {} })
	end,
	RepairKit = function(player: Player, reward: Reward): boolean
		return WalletService.addRepairKits(player, reward.amount)
	end,
	DigBoost = function(player: Player, reward: Reward): boolean
		return BoostService.add(player, "Dig", reward.amount)
	end,
	ResourceBoost = function(player: Player, reward: Reward): boolean
		return BoostService.add(player, "Resource", reward.amount)
	end,
	ServerBoost = function(player: Player, reward: Reward): boolean
		return BoostService.add(player, "Server", reward.amount)
	end,
	-- QuestService sets the one for Quests.
}

-- For systems that deliver a reward of their own. Call it from an Init. A receipt
-- without a giver stays open, and Roblox refunds it.
function PurchaseService.setReward(kind: string, giver: Giver)
	assert(not givers[kind], `"{kind}" already has a giver`)
	givers[kind] = giver
end

local function onReceipt(receipt: Marketplace.Receipt, offer: Offer): boolean
	local reward = offer.reward
	local giver = if reward then givers[reward.kind] else nil
	if not reward or not giver then
		return false
	end
	local payer: Player? = nil
	local outcome = Receipts.settle(receipt.PurchaseId, MonetizationConfig.receiptsKept, {
		visit = function(): PlayerSchema.PlayerData?
			local player, data = SessionService.waitForSaveable(
				receipt.PlayerId,
				MonetizationConfig.receiptWaitSeconds
			)
			payer = player
			return data
		end,
		give = function(_data: PlayerSchema.PlayerData): boolean
			return payer ~= nil and giver(payer, reward)
		end,
		save = function(): boolean
			return payer ~= nil and SessionService.save(payer)
		end,
	})
	local isLate = announced[receipt.PurchaseId] == true
	if payer and (outcome == "Confirmed" or (outcome == "Repeated" and isLate)) then
		announced[receipt.PurchaseId] = nil
		NetworkService.tell(payer, "PurchaseResult", offer.key, true)
	elseif payer and outcome == "NotYet" and not isLate then
		announced[receipt.PurchaseId] = true
		NetworkService.tell(payer, "PurchaseResult", offer.key, false)
	end
	return outcome ~= "NotYet"
end

local function onPassBought(player: Player, offer: Offer)
	NetworkService.tell(
		player,
		"PurchaseResult",
		offer.key,
		EntitlementService.confirm(player, offer.key)
	)
end

function PurchaseService.Init()
	Marketplace.bindReceipts(onReceipt)
	Marketplace.publish()
	Marketplace.onPassPrompt(onPassBought)

	-- The pretend shop's window. Marketplace refuses all of it outside Studio.
	NetworkService.bind("MockPurchase", function(player: Player, key: string)
		local offer = Entitlements.offer(key)
		if not offer or offer.comingSoon or not Marketplace.isMock() then
			return
		end
		if offer.kind == "GamePass" then
			Marketplace.mockSetPass(player.UserId, key, true)
			onPassBought(player, offer)
		else
			Marketplace.mockRedeliver(player.UserId)
			Marketplace.mockReceipt(player.UserId, key)
		end
	end)
end

function PurchaseService.Start()
	-- Roblox does this by itself for real receipts.
	Players.PlayerAdded:Connect(function(player: Player)
		Marketplace.mockRedeliver(player.UserId)
	end)
end

return PurchaseService
