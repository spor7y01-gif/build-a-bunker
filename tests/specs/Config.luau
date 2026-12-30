--!strict
-- Catches catalog mistakes that would otherwise only show up in play.
local DisasterCatalog = require("../../src/shared/Config/DisasterCatalog")
local GameConfig = require("../../src/shared/Config/GameConfig")
local MaterialCatalog = require("../../src/shared/Config/MaterialCatalog")
local ProductCatalog = require("../../src/shared/Config/ProductCatalog")
local RemoteDefinitions = require("../../src/shared/Net/RemoteDefinitions")
local StructureCatalog = require("../../src/shared/Config/StructureCatalog")
local AssetCatalog = require("../../src/shared/Config/AssetCatalog")
local AssetStyles = require("../../src/shared/Config/AssetStyles")
local PaintCatalog = require("../../src/shared/Config/PaintCatalog")
local TierCatalog = require("../../src/shared/Config/TierCatalog")
local ToolCatalog = require("../../src/shared/Config/ToolCatalog")

local function assertUnique(entries: { any }, field: string)
	local seen = {}
	for _, entry in entries do
		assert(not seen[entry[field]], `duplicate {field} {entry[field]}`)
		seen[entry[field]] = true
	end
end

return {
	["ids are unique"] = function()
		assertUnique(DisasterCatalog, "id")
		assertUnique(MaterialCatalog, "id")
		assertUnique(StructureCatalog, "id")
		assertUnique(ToolCatalog, "id")
		assertUnique(ProductCatalog, "key")
	end,

	["materials are diggable and the first layer has a base"] = function()
		local surfaceBase = false
		for _, material in MaterialCatalog do
			assert(string.match(material.colorHex, "^#%x%x%x%x%x%x$"), material.id)
			assert(material.hardness > 0 and material.sellPrice > 0, material.id)
			assert(material.minLayer < GameConfig.plotCells.y, `{material.id} is below the plot`)
			assert((material.kind == "ore") == (material.oreChance > 0), material.id)
			surfaceBase = surfaceBase or (material.kind == "base" and material.minLayer == 0)
		end
		assert(surfaceBase, "nothing fills layer 0")
	end,

	["each tool costs more and digs faster than the last"] = function()
		assert(ToolCatalog[1].id == GameConfig.startingToolId and ToolCatalog[1].price == 0)
		local digging = {}
		for _, tool in ToolCatalog do
			if tool.kind == "Dig" then
				table.insert(digging, tool)
			end
		end
		for i = 2, #digging do
			local last, tool = digging[i - 1], digging[i]
			assert(tool.unlockLevel >= last.unlockLevel, tool.id)
			assert(tool.price > last.price, tool.id)
			assert(tool.power / tool.cooldownSeconds > last.power / last.cooldownSeconds, tool.id)
		end
	end,

	["structures are complete and refer to things that exist"] = function()
		local materials = {}
		for _, material in MaterialCatalog do
			materials[material.id] = true
		end
		local rarities = { Common = true, Uncommon = true, Rare = true, Epic = true }
		local slots = { Floor = true, Ceiling = true, Body = true, Wall = true, Mount = true }
		for _, structure in StructureCatalog do
			local id = structure.id
			assert(AssetCatalog.structures[id], `{id} has no model`)
			assert(#structure.displayName > 0 and #structure.description > 0, id)
			assert(rarities[structure.rarity] and slots[structure.slot], id)
			assert(structure.price > 0 and structure.durability > 0, id)
			assert(structure.unlockLayer < GameConfig.plotCells.y, id)
			for materialId, count in structure.materials do
				assert(materials[materialId] and count > 0, id)
			end
			local cells = structure.sizeCells
			if structure.slot ~= "Body" then
				assert(cells.x == 1 and cells.y == 1 and cells.z == 1, `{id} must fill one cell`)
			end
			assert(not structure.paintSlot or AssetStyles.slots[structure.paintSlot], id)
		end
	end,

	["tiers and paints fit the saved layout format"] = function()
		assertUnique(TierCatalog, "id")
		assert(#TierCatalog <= 4, "too many tiers")
		for _, tier in TierCatalog do
			assert(AssetStyles.variants[tier.id], tier.id)
		end
		assertUnique(PaintCatalog, "code")
		for _, paint in PaintCatalog do
			assert(paint.code % 1 == 0 and paint.code >= 1 and paint.code <= 31)
			assert(string.match(paint.colorHex, "^#%x%x%x%x%x%x$"), paint.displayName)
		end
	end,

	["every disaster can be survived with structures in the catalog"] = function()
		local produced = { power = 0, air = 0, water = 0 }
		for _, structure in StructureCatalog do
			produced.power = math.max(produced.power, structure.power)
			produced.air = math.max(produced.air, structure.air)
			produced.water = math.max(produced.water, structure.water)
			assert(structure.price > 0, structure.id)
		end
		for _, disaster in DisasterCatalog do
			assert(disaster.weight > 0 and disaster.warningSeconds >= 30, disaster.id)
			assert(disaster.powerPerOccupant <= produced.power, disaster.id)
			assert(disaster.airPerOccupant <= produced.air, disaster.id)
			assert(disaster.waterPerOccupant <= produced.water, disaster.id)
		end
	end,

	["products disclose what they do"] = function()
		for _, product in ProductCatalog do
			assert(#product.disclosure > 0 and product.robloxId >= 0, product.key)
		end
	end,

	["remotes are limited, and ClientReady takes no arguments"] = function()
		for name, definition in RemoteDefinitions do
			assert(definition.burst >= 1 and definition.perSecond > 0, name)
		end
		assert(RemoteDefinitions.ClientReady.validate())
		assert(not RemoteDefinitions.ClientReady.validate(nil))
		assert(RemoteDefinitions.SetBuilder.validate(1, true))
		assert(not RemoteDefinitions.SetBuilder.validate(0 / 0, true))
		assert(not RemoteDefinitions.SetBuilder.validate(1, "yes"))

		local place = RemoteDefinitions.PlaceStructure.validate
		assert(place("Stool", 1, 2, 3, 4, 0))
		assert(not place() and not place("Stool", 1, 2, 3, 4) and not place(5, 1, 2, 3, 4, 0))
		for _, bad in { 0 / 0, math.huge, 1.5, "1", {} } :: { any } do
			assert(not place("Stool", bad, 2, 3, 4, 0), `accepted {bad}`)
			assert(not RemoteDefinitions.Dig.validate(1, bad, 3, 4), `accepted {bad}`)
		end
	end,
}
