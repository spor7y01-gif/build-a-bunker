--!strict
-- Catches catalog mistakes that would otherwise only show up in play.
local DisasterCatalog = require("../../src/shared/Config/DisasterCatalog")
local GameConfig = require("../../src/shared/Config/GameConfig")
local MaterialCatalog = require("../../src/shared/Config/MaterialCatalog")
local ProductCatalog = require("../../src/shared/Config/ProductCatalog")
local RemoteDefinitions = require("../../src/shared/Net/RemoteDefinitions")
local StructureCatalog = require("../../src/shared/Config/StructureCatalog")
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
		for i = 2, #ToolCatalog do
			local last, tool = ToolCatalog[i - 1], ToolCatalog[i]
			assert(tool.price > last.price, tool.id)
			assert(
				tool.digPower / tool.cooldownSeconds > last.digPower / last.cooldownSeconds,
				tool.id
			)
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
	end,
}
