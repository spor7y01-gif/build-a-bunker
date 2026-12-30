--!strict
-- The maths of levels, tool upgrades and trades. The server decides with these and clients show the
-- same numbers.

local EconomyConfig = require("../Config/EconomyConfig")
local MaterialCatalog = require("../Config/MaterialCatalog")
local ProgressionConfig = require("../Config/ProgressionConfig")
local ToolCatalog = require("../Config/ToolCatalog")
local ToolUpgradeConfig = require("../Config/ToolUpgradeConfig")
local BuildCost = require("./BuildCost")

type Cost = BuildCost.Cost

local Progression = {}

-- Experience needed to go from this level to the next, or nil at the last one.
function Progression.xpForNext(level: number): number?
	if level >= ProgressionConfig.maxLevel then
		return nil
	end
	return math.floor(ProgressionConfig.xpBase * level ^ ProgressionConfig.xpGrowth)
end

-- The level for a total, and how much of the next level is done.
function Progression.levelFor(xp: number): (number, number)
	local level = 1
	local left = xp
	while true do
		local needed = Progression.xpForNext(level)
		if not needed or left < needed then
			return level, left
		end
		left -= needed
		level += 1
	end
end

function Progression.tool(toolId: string): ToolCatalog.Tool?
	for _, tool in ToolCatalog do
		if tool.id == toolId then
			return tool
		end
	end
	return nil
end

function Progression.material(materialId: string): MaterialCatalog.Material?
	for _, material in MaterialCatalog do
		if material.id == materialId then
			return material
		end
	end
	return nil
end

function Progression.toolPower(tool: ToolCatalog.Tool, level: number): number
	return tool.power * (1 + ToolUpgradeConfig.powerPerLevel * (level - 1))
end

-- The cost of upgrading from `level`, or nil at the last one.
function Progression.toolUpgrade(tool: ToolCatalog.Tool, level: number): Cost?
	if level >= ToolUpgradeConfig.maxLevel then
		return nil
	end
	return {
		cash = math.floor(tool.upgradePrice * ToolUpgradeConfig.priceGrowth ^ (level - 1)),
		materials = { Scrap = ToolUpgradeConfig.scrapPerLevel * level },
	}
end

function Progression.saleValue(
	material: MaterialCatalog.Material,
	count: number,
	rate: number
): number
	return math.floor(material.sellPrice * count * rate)
end

function Progression.recipe(recipeId: string): EconomyConfig.Recipe?
	for _, recipe in EconomyConfig.recipes do
		if recipe.id == recipeId then
			return recipe
		end
	end
	return nil
end

-- "$20 + 3 Wood", for buttons and messages. Cash is left out when there is none.
function Progression.costText(cost: Cost): string
	local parts: { string } = {}
	if cost.cash > 0 then
		table.insert(parts, `${cost.cash}`)
	end
	for _, material in MaterialCatalog do
		local count = cost.materials[material.id]
		if count then
			table.insert(parts, `{count} {material.displayName}`)
		end
	end
	return if #parts > 0 then table.concat(parts, " + ") else "Free"
end

return Progression
