--!strict
-- What a machine makes, uses and stores, in a few words.

local StructureCatalog = require("../Config/StructureCatalog")
local Tiers = require("./Tiers")

local MachineFacts = {}

local function short(value: number): string
	return tostring(math.round(value * 100) / 100)
end

-- Empty for anything that is not a machine.
function MachineFacts.summary(structure: StructureCatalog.Structure, tier: number): string
	local output = Tiers.output(structure, tier)
	local facts: { string } = {}
	local function balance(value: number, what: string)
		if value > 0 then
			table.insert(facts, `makes {short(value * output)} {what}`)
		elseif value < 0 then
			table.insert(facts, `uses {short(-value)} {what}`)
		end
	end
	local function gives(value: number?, before: string, after: string)
		if value then
			table.insert(facts, `{before}{short(value * output)}{after}`)
		end
	end
	balance(structure.power, "power")
	balance(structure.air, "air")
	balance(structure.water, "water")
	balance(structure.food, "food")
	if structure.fuelPerMinute then
		table.insert(facts, `burns {short(structure.fuelPerMinute)} fuel a minute`)
	end
	gives(structure.chargeStorage, "stores ", " power")
	gives(structure.waterStorage, "stores ", " water")
	gives(structure.foodStorage, "stores ", " food")
	gives(structure.fuelStorage, "holds ", " fuel")
	gives(structure.heat, "gives ", " warmth")
	gives(structure.cooling, "takes away ", " heat")
	if structure.wasteHeat then
		table.insert(facts, `gives off {short(structure.wasteHeat)} heat`)
	end
	if structure.surgeProtection then
		table.insert(facts, `saves {math.floor(structure.surgeProtection * output)} machines`)
	end
	if #facts == 0 then
		return ""
	end
	local text = table.concat(facts, ", ")
	return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

return MachineFacts
