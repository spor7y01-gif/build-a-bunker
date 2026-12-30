--!strict
-- When something may be offered for sale, and what a look or a boost comes down to. The storefront follows
-- these before it opens a purchase window.

local LookCatalog = require("../Config/LookCatalog")
local MonetizationConfig = require("../Config/MonetizationConfig")
local QuestCatalog = require("../Config/QuestCatalog")

export type Situation = {
	phase: string, -- Of the disaster.
	saveState: string?, -- The player's SaveState attribute.
	owned: boolean, -- For a game pass.
	boostSeconds: number, -- What is left of the boost that this would add to.
	extraQuests: number, -- Bought quests that are not done yet.
}

-- What a look is set to when the player wants none.
local OFF = "Off"

local StoreRules = { OFF = OFF }

-- Whether an offer exists as far as the game is concerned.
function StoreRules.isAvailable(offer: MonetizationConfig.Offer): boolean
	return offer.robloxId > 0 and offer.comingSoon == nil
end

-- Why an available offer cannot be bought right now, or nil when it can.
function StoreRules.problem(offer: MonetizationConfig.Offer, now: Situation): string?
	if offer.kind == "GamePass" and now.owned then
		return "you already own it"
	end
	-- Nobody should be sold anything while they are frightened or in a hurry.
	if now.phase == "Preparation" or now.phase == "Active" then
		return "the shop is closed until the disaster is over"
	end
	local reward = offer.reward
	if reward then
		-- Fulfillment waits for a save, so buying would take the money and give nothing for now.
		if now.saveState ~= nil then
			return "your game is not being saved right now"
		end
		local isBoost = reward.kind == "DigBoost"
			or reward.kind == "ResourceBoost"
			or reward.kind == "ServerBoost"
		if isBoost and now.boostSeconds + reward.amount > MonetizationConfig.mostBoostSeconds then
			return "you have plenty of this boost left"
		end
		if reward.kind == "Quests" and now.extraQuests >= QuestCatalog.mostExtraOpen then
			return "finish the extra quests you have first"
		end
	end
	return nil
end

-- The look a player shows of one kind: what they chose if they still have it, or the first they have.
function StoreRules.activeLook(
	kind: LookCatalog.Kind,
	owned: { [string]: boolean },
	chosen: string?
): string?
	if chosen == OFF then
		return nil
	end
	local first: string? = nil
	for _, look in LookCatalog do
		if look.kind == kind and owned[look.id] then
			if look.id == chosen then
				return look.id
			end
			first = first or look.id
		end
	end
	return first
end

-- Counts one piece picked up during a boost. Returns the new count, and whether this one counts twice.
function StoreRules.countPiece(count: number): (number, boolean)
	local after = count + 1
	if after >= MonetizationConfig.bonusPieceEvery then
		return 0, true
	end
	return after, false
end

return StoreRules
