--!strict
-- Every structure, tool and material as one list, for the encyclopedia. It is made from the catalogs, so
-- an item that is added to a catalog appears here without more code.

local CosmeticCatalog = require("../Config/CosmeticCatalog")
local MaterialCatalog = require("../Config/MaterialCatalog")
local StructureCatalog = require("../Config/StructureCatalog")
local ToolCatalog = require("../Config/ToolCatalog")
local ToolUpgradeConfig = require("../Config/ToolUpgradeConfig")
local BunkerLayout = require("./BunkerLayout")
local MachineFacts = require("./MachineFacts")
local Progression = require("./Progression")
local Tiers = require("./Tiers")

export type Kind = "Structure" | "Tool" | "Material"
export type Fact = { label: string, value: string }
export type Item = {
	key: string, -- Unique over all kinds.
	id: string, -- In its own catalog.
	kind: Kind,
	displayName: string,
	description: string,
	category: string,
	subcategory: string,
	rarity: string,
	unlock: string, -- What it takes, in words.
	unlockOrder: number, -- Earliest first.
	facts: { Fact },
}

local ItemIndex = {}

ItemIndex.categories = { "Rooms", "Furniture", "Machines", "Collections", "Tools", "Materials" }
ItemIndex.rarities = { "Common", "Uncommon", "Rare", "Epic" }

local MACHINES = { Power = true, Air = true, Water = true, Food = true, Heat = true }

local function capital(text: string): string
	return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

local collectionNames: { [string]: string } = {}
for _, collection in CosmeticCatalog do
	collectionNames[collection.id] = collection.displayName
end

local function structureGroup(structure: StructureCatalog.Structure): (string, string)
	if structure.collection then
		return "Collections", collectionNames[structure.collection]
	end
	if structure.trophy then
		return "Furniture", "Trophies"
	elseif MACHINES[structure.category] then
		return "Machines", structure.category
	elseif structure.category == "Storage" then
		return "Furniture", "Storage"
	elseif structure.category == "Furniture" then
		return "Furniture", "Comfort"
	elseif structure.canOpen then
		return "Rooms", "Doors"
	elseif structure.slot == "Body" then
		return "Rooms", "Supports and ways up"
	end
	return "Rooms", "Walls, floors and ceilings"
end

local function fromStructure(structure: StructureCatalog.Structure): Item
	local category, subcategory = structureGroup(structure)
	local size = structure.sizeCells
	local facts: { Fact } = {
		{
			label = "Costs",
			value = Progression.costText({
				cash = structure.price,
				materials = structure.materials,
			}),
		},
		{ label = "Size", value = `{size.x} × {size.z} blocks, {size.y} high` },
		{ label = "Durability", value = tostring(structure.durability) },
	}
	local work = MachineFacts.summary(structure, 1)
	if work ~= "" then
		table.insert(facts, { label = "Works", value = work })
	end
	if structure.storageSlots > 0 then
		table.insert(facts, {
			label = "Stores",
			value = `{structure.storageSlots} more of each resource`,
		})
	end
	if structure.supportsCeiling then
		table.insert(facts, { label = "Holds", value = "Wide ceilings above it" })
	end
	local names: { string } = {}
	local tier = 1
	while true do
		local entry = Tiers.get(structure, tier)
		if not entry then
			break
		end
		table.insert(names, entry.displayName)
		tier += 1
	end
	if #names > 1 then
		table.insert(facts, { label = "Upgrades", value = table.concat(names, ", ") })
	end
	local free = structure.unlockTier <= 1
		and structure.unlockLayer <= 0
		and structure.collection == nil
		and structure.trophy == nil
	return {
		key = `Structure.{structure.id}`,
		id = structure.id,
		kind = "Structure",
		displayName = structure.displayName,
		description = structure.description,
		category = category,
		subcategory = subcategory,
		rarity = structure.rarity,
		unlock = if free then "From the start" else capital(BunkerLayout.lockText(structure)),
		-- Passes stand after everything that is played for.
		unlockOrder = if structure.collection
			then 1000
			elseif structure.trophy then 900
			else structure.unlockTier * 100 + structure.unlockLayer,
		facts = facts,
	}
end

local function fromTool(tool: ToolCatalog.Tool): Item
	return {
		key = `Tool.{tool.id}`,
		id = tool.id,
		kind = "Tool",
		displayName = tool.displayName,
		description = tool.description,
		category = "Tools",
		subcategory = if tool.kind == "Dig" then "Digging" else "Repair",
		rarity = tool.rarity,
		unlock = if tool.unlockLevel <= 1
			then "From the start"
			else `Needs level {tool.unlockLevel}`,
		unlockOrder = 100 + tool.unlockLevel,
		facts = {
			{
				label = "Costs",
				value = Progression.costText({ cash = tool.price, materials = tool.materials }),
			},
			{
				label = "Power",
				value = `{tool.power}, up to {Progression.toolPower(
					tool,
					ToolUpgradeConfig.maxLevel
				)}`,
			},
			{ label = "Speed", value = `One swing every {tool.cooldownSeconds} s` },
			{ label = "Upgrades", value = `{ToolUpgradeConfig.maxLevel} levels` },
		},
	}
end

local function fromMaterial(material: MaterialCatalog.Material): Item
	local made = material.kind == "made"
	local facts: { Fact } = { { label = "Sells for", value = `${material.sellPrice}` } }
	if material.buyPrice > 0 then
		table.insert(facts, { label = "Costs", value = `${material.buyPrice} at the exchange` })
	end
	if not made then
		table.insert(facts, { label = "Hardness", value = tostring(material.hardness) })
	end
	return {
		key = `Material.{material.id}`,
		id = material.id,
		kind = "Material",
		displayName = material.displayName,
		description = material.description,
		category = "Materials",
		subcategory = if material.group == "Haul" then "To sell" else "For building",
		rarity = material.rarity,
		unlock = if made
			then "Made or bought"
			elseif material.minLayer <= 0 then "From the first layer"
			else `Found from layer {material.minLayer + 1}`,
		unlockOrder = 100 + material.minLayer,
		facts = facts,
	}
end

-- In catalog order.
function ItemIndex.all(): { Item }
	local items: { Item } = {}
	for _, structure in StructureCatalog do
		table.insert(items, fromStructure(structure))
	end
	for _, tool in ToolCatalog do
		table.insert(items, fromTool(tool))
	end
	for _, material in MaterialCatalog do
		table.insert(items, fromMaterial(material))
	end
	return items
end

-- Whether every word that was typed is somewhere in the item. Empty text matches everything.
function ItemIndex.matches(haystack: string, typed: string): boolean
	local lowered = string.lower(haystack)
	for word in string.gmatch(string.lower(typed), "%S+") do
		if not string.find(lowered, word, 1, true) then
			return false
		end
	end
	return true
end

return ItemIndex
