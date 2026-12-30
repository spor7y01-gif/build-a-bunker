--!strict
-- What a structure can be upgraded to: better materials for the pieces of a room, and higher marks for
-- machines. Everything else has a single tier.

local MachineTierCatalog = require("../Config/MachineTierCatalog")
local StructureCatalog = require("../Config/StructureCatalog")
local TierCatalog = require("../Config/TierCatalog")

-- What both catalogs have in common.
export type Tier = {
	id: string,
	displayName: string,
	durabilityFactor: number,
	priceFactor: number,
	materials: { [string]: number },
}

local Tiers = {}

-- Nil when the structure does not come in this tier. A structure without upgrades has no tiers at all.
function Tiers.get(structure: StructureCatalog.Structure, tier: number): Tier?
	if structure.hasMarks then
		return MachineTierCatalog[tier]
	end
	return if structure.hasTiers then TierCatalog[tier] else nil
end

function Tiers.durability(structure: StructureCatalog.Structure, tier: number): number
	local entry = Tiers.get(structure, tier)
	return structure.durability * (if entry then entry.durabilityFactor else 1)
end

-- How many times its catalog numbers a machine gives.
function Tiers.output(structure: StructureCatalog.Structure, tier: number): number
	local entry = if structure.hasMarks then MachineTierCatalog[tier] else nil
	return if entry then entry.outputFactor else 1
end

return Tiers
