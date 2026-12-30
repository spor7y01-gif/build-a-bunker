--!strict
-- What a set of game passes adds up to, and which pass something comes with. The server decides who owns a
-- pass. Clients use this to explain and to preview.

local MonetizationConfig = require("../Config/MonetizationConfig")

export type Entitlements = {
	collections: { [string]: boolean },
	looks: { [string]: boolean },
	bunkerSlots: number, -- In all, so 1 without any pass.
	blueprints: number,
	undoSteps: number, -- Extra.
	undoSeconds: number, -- Extra.
	paints: boolean,
}

local Entitlements = {}

local byKey: { [string]: MonetizationConfig.Offer } = {}
local passOfCollection: { [string]: MonetizationConfig.Offer } = {}
local passOfLook: { [string]: MonetizationConfig.Offer } = {}
for _, offer in MonetizationConfig.offers do
	byKey[offer.key] = offer
	if offer.grants then
		for _, id in offer.grants.collections or {} do
			passOfCollection[id] = offer
		end
		for _, id in offer.grants.looks or {} do
			passOfLook[id] = offer
		end
	end
end

function Entitlements.offer(key: string): MonetizationConfig.Offer?
	return byKey[key]
end

function Entitlements.passOfCollection(collectionId: string): MonetizationConfig.Offer?
	return passOfCollection[collectionId]
end

function Entitlements.passOfLook(lookId: string): MonetizationConfig.Offer?
	return passOfLook[lookId]
end

-- `owned` holds the keys of the passes a player has.
function Entitlements.sum(owned: { [string]: boolean }): Entitlements
	local total: Entitlements = {
		collections = {},
		looks = {},
		bunkerSlots = 1,
		blueprints = 0,
		undoSteps = 0,
		undoSeconds = 0,
		paints = false,
	}
	for _, offer in MonetizationConfig.offers do
		local grants = offer.grants
		if not grants or not owned[offer.key] then
			continue
		end
		for _, id in grants.collections or {} do
			total.collections[id] = true
		end
		for _, id in grants.looks or {} do
			total.looks[id] = true
		end
		total.bunkerSlots += grants.bunkerSlots or 0
		total.blueprints += grants.blueprints or 0
		total.undoSteps += grants.undoSteps or 0
		total.undoSeconds += grants.undoSeconds or 0
		total.paints = total.paints or grants.paints == true
	end
	return total
end

return Entitlements
