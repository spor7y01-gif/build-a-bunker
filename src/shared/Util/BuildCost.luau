--!strict
-- What building costs and what selling returns. The server charges with these, and the client
-- shows the same numbers.

local BuildConfig = require("../Config/BuildConfig")
local StructureCatalog = require("../Config/StructureCatalog")
local Tiers = require("./Tiers")

export type Cost = { cash: number, materials: { [string]: number } }

local BuildCost = {}

function BuildCost.place(structure: StructureCatalog.Structure): Cost
	return { cash = structure.price, materials = table.clone(structure.materials) }
end

-- The cost of going from `tier` to the next one, or nil when there is none.
function BuildCost.upgrade(structure: StructureCatalog.Structure, tier: number): Cost?
	local nextTier = Tiers.get(structure, tier + 1)
	if not nextTier then
		return nil
	end
	return {
		cash = math.ceil(structure.price * nextTier.priceFactor),
		materials = table.clone(nextTier.materials),
	}
end

-- Everything that was paid for a structure to get it to `tier`.
function BuildCost.total(structure: StructureCatalog.Structure, tier: number): Cost
	local total = BuildCost.place(structure)
	for paidTier = 1, tier - 1 do
		local step = BuildCost.upgrade(structure, paidTier)
		if step then
			total.cash += step.cash
			for id, count in step.materials do
				total.materials[id] = (total.materials[id] or 0) + count
			end
		end
	end
	return total
end

-- What selling returns. Rounds down, so buying and selling never makes a profit.
function BuildCost.refund(structure: StructureCatalog.Structure, tier: number): Cost
	local total = BuildCost.total(structure, tier)
	local refund: Cost = { cash = math.floor(total.cash * BuildConfig.refundRate), materials = {} }
	for id, count in total.materials do
		local returned = math.floor(count * BuildConfig.refundRate)
		if returned > 0 then
			refund.materials[id] = returned
		end
	end
	return refund
end

return BuildCost
