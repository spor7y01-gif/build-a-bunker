--!strict
-- Balance rules that keep the economy closed, and how long the first minutes take.
local BuildConfig = require("../../src/shared/Config/BuildConfig")
local BuildCost = require("../../src/shared/Util/BuildCost")
local BunkerTierCatalog = require("../../src/shared/Config/BunkerTierCatalog")
local EconomyConfig = require("../../src/shared/Config/EconomyConfig")
local DisasterCatalog = require("../../src/shared/Config/DisasterCatalog")
local GameConfig = require("../../src/shared/Config/GameConfig")
local MaterialCatalog = require("../../src/shared/Config/MaterialCatalog")
local Progression = require("../../src/shared/Util/Progression")
local ProgressionConfig = require("../../src/shared/Config/ProgressionConfig")
local RemoteDefinitions = require("../../src/shared/Net/RemoteDefinitions")
local StructureCatalog = require("../../src/shared/Config/StructureCatalog")
local ToolCatalog = require("../../src/shared/Config/ToolCatalog")
local ToolUpgradeConfig = require("../../src/shared/Config/ToolUpgradeConfig")

local QuestCatalog = require("../../src/shared/Config/QuestCatalog")

local STATS: { [string]: boolean } = {
	cellsDug = true,
	deepestLayer = true,
	structuresPlaced = true,
	mostStructures = true,
	cashEarned = true,
	bunkerTier = true,
	toolsOwned = true,
	toolUpgrades = true,
	disastersSurvived = true,
	disastersIntact = true,
	repairs = true,
	mostRunning = true,
	bestMachine = true,
	comfortMinutes = true,
	disastersSeen = true,
	hardSurvived = true,
	coopSurvivals = true,
	rescues = true,
	oreDug = true,
	smelted = true,
	roomsSealed = true,
	drillsPassed = true,
	bunkersVisited = true,
	contestsFinished = true,
	contestsWon = true,
	tradesDone = true,
	questsDone = true,
	stars = true,
}
for _, disaster in DisasterCatalog do
	STATS[`survived_{disaster.id}`] = true
end

local function checkMaterials(materials: { [string]: number }, owner: string)
	for id, count in materials do
		assert(Progression.material(id), `{owner} uses unknown material {id}`)
		assert(count > 0 and count % 1 == 0, owner)
	end
end

local function obtainable(id: string): boolean
	local material = assert(Progression.material(id), id)
	return material.kind ~= "made" or material.buyPrice > 0
end

return {
	["buying and selling never makes a profit"] = function()
		for _, material in MaterialCatalog do
			if material.buyPrice > 0 then
				assert(
					material.buyPrice > material.sellPrice * EconomyConfig.exchangeRate,
					material.id
				)
			end
			assert(material.kind ~= "made" or material.group == "Resource", material.id)
		end
	end,

	["smelting what was bought never makes a profit"] = function()
		for _, recipe in EconomyConfig.recipes do
			checkMaterials(recipe.takes, recipe.id)
			checkMaterials(recipe.gives, recipe.id)
			local cost, worth, canBuyAll = 0, 0, true
			for id, count in recipe.takes do
				local material = Progression.material(id) :: MaterialCatalog.Material
				canBuyAll = canBuyAll and material.buyPrice > 0
				cost += material.buyPrice * count
			end
			for id, count in recipe.gives do
				worth += (Progression.material(id) :: MaterialCatalog.Material).sellPrice * count
			end
			assert(not canBuyAll or cost >= worth, recipe.id)
		end
	end,

	["buying a structure and selling it back never makes a profit in materials"] = function()
		for _, structure in StructureCatalog do
			local paid, back = BuildCost.place(structure), BuildCost.refund(structure, 1)
			local function worth(cost: BuildCost.Cost, field: "buyPrice" | "sellPrice"): number
				local total = cost.cash
				for id, count in cost.materials do
					total += (Progression.material(id) :: any)[field] * count
				end
				return total
			end
			assert(worth(back, "sellPrice") < worth(paid, "buyPrice"), structure.id)
		end
	end,

	["sales are rounded down"] = function()
		local dirt = Progression.material("Dirt") :: MaterialCatalog.Material
		assert(Progression.saleValue(dirt, 5, 0.8) == 4)
		assert(Progression.saleValue(dirt, 1, 0.8) == 0)
	end,

	["levels take longer each time and stop at the last"] = function()
		local total, last = 0, 0
		for level = 1, ProgressionConfig.maxLevel - 1 do
			local needed = assert(Progression.xpForNext(level))
			assert(needed > last, `level {level}`)
			assert(Progression.levelFor(total) == level)
			assert(Progression.levelFor(total + needed - 1) == level)
			total += needed
			last = needed
		end
		assert(Progression.levelFor(total * 10) == ProgressionConfig.maxLevel)
	end,

	["every tool can be bought and upgraded"] = function()
		for _, tool in ToolCatalog do
			checkMaterials(tool.materials, tool.id)
			for id in tool.materials do
				assert(obtainable(id), `{tool.id} needs {id}`)
			end
			assert(tool.unlockLevel <= ProgressionConfig.maxLevel, tool.id)
			local power, cash = 0, 0
			for level = 1, ToolUpgradeConfig.maxLevel do
				assert(Progression.toolPower(tool, level) > power, tool.id)
				power = Progression.toolPower(tool, level)
				local cost = Progression.toolUpgrade(tool, level)
				assert((cost == nil) == (level == ToolUpgradeConfig.maxLevel), tool.id)
				if cost then
					assert(cost.cash > cash, tool.id)
					cash = cost.cash
				end
			end
		end
	end,

	["each bunker tier costs and gives more, and its materials fit in the one before"] = function()
		assert(BunkerTierCatalog[1].cash == 0)
		for i = 2, #BunkerTierCatalog do
			local last, tier = BunkerTierCatalog[i - 1], BunkerTierCatalog[i]
			assert(tier.cash > last.cash and tier.playerLevel >= last.playerLevel, tier.id)
			assert(tier.layer >= last.layer and tier.layer <= GameConfig.plotCells.y, tier.id)
			assert(tier.backpackCapacity > last.backpackCapacity, tier.id)
			assert(tier.storagePerResource > last.storagePerResource, tier.id)
			assert(tier.maxStructures > last.maxStructures, tier.id)
			checkMaterials(tier.materials, tier.id)
			for id, count in tier.materials do
				assert(count <= last.storagePerResource + last.backpackCapacity, `{tier.id} {id}`)
			end
		end
		assert(BunkerTierCatalog[#BunkerTierCatalog].maxStructures <= BuildConfig.maxStructures)
		for _, structure in StructureCatalog do
			assert(BunkerTierCatalog[structure.unlockTier], structure.id)
		end
	end,

	["goals count stats that exist and rewards are real"] = function()
		local seen = {}
		for _, list in
			{
				ProgressionConfig.tutorial,
				ProgressionConfig.achievements,
				QuestCatalog.daily,
				QuestCatalog.weekly,
			} :: { { any } }
		do
			for _, entry in list do
				assert(not seen[entry.id], `duplicate {entry.id}`)
				seen[entry.id] = true
				assert(STATS[entry.stat], `{entry.id} counts {entry.stat}`)
				assert(entry.goal > 0 and entry.reward.xp >= 0 and entry.reward.cash >= 0, entry.id)
				checkMaterials(entry.reward.materials, entry.id)
			end
		end
		for day, reward in ProgressionConfig.dailyRewards do
			assert(reward.cash > 0 and reward.xp >= 0)
			checkMaterials(reward.materials, `day {day}`)
		end
	end,

	["the first bunker upgrade is paid for by the first three tutorial steps"] = function()
		local cash = GameConfig.startingCash
		local wood = 0
		local tutorial = ProgressionConfig.tutorial
		for i = 1, 3 do
			cash += tutorial[i].reward.cash
			wood += tutorial[i].reward.materials.Wood or 0
		end
		-- Selling five dirt, and then the dearest thing the tutorial suggests.
		local dirt = Progression.material("Dirt") :: MaterialCatalog.Material
		cash += Progression.saleValue(dirt, 5, EconomyConfig.sellBoxRate)
		cash -= 6
		local shelter = BunkerTierCatalog[2]
		assert(cash >= shelter.cash, `only ${cash}`)
		assert(wood >= (shelter.materials.Wood or 0))
		assert(shelter.playerLevel == 1 and shelter.layer == 1)
	end,

	["trade messages need a sensible count"] = function()
		for _, name in { "SellMaterial", "BuyMaterial", "Refine" } do
			local validate = RemoteDefinitions[name].validate
			assert(validate("Wood", 1) and validate("Wood", EconomyConfig.maxTradeCount), name)
			for _, bad in
				{ 0, -1, 1.5, 0 / 0, math.huge, "1", {}, EconomyConfig.maxTradeCount + 1 } :: { any }
			do
				assert(not validate("Wood", bad), `{name} accepted {bad}`)
			end
			assert(not validate("Wood") and not validate(1, 1) and not validate("Wood", 1, 1), name)
		end
		for _, name in { "SellHaul", "UpgradeBunker", "ClaimDaily" } do
			assert(RemoteDefinitions[name].validate())
			assert(not RemoteDefinitions[name].validate(1), name)
		end
		for _, name in { "BuyTool", "EquipTool", "UpgradeTool" } do
			assert(RemoteDefinitions[name].validate("Pickaxe"))
			assert(not RemoteDefinitions[name].validate({}), name)
		end
	end,
}
