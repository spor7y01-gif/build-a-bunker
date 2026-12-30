--!strict
-- The rules of disasters and what a bunker can stand up to. What disasters do to players needs Roblox,
-- and is tested by tests/studio/Phase4.server.luau.
local fs = require("@lune/fs")

local BunkerChecks = require("../../src/shared/Util/BunkerChecks")
local BunkerLayout = require("../../src/shared/Util/BunkerLayout")
local BunkerSystems = require("../../src/shared/Util/BunkerSystems")
local DisasterCatalog = require("../../src/shared/Config/DisasterCatalog")
local DisasterConfig = require("../../src/shared/Config/DisasterConfig")
local DisasterRules = require("../../src/shared/Util/DisasterRules")
local GameConfig = require("../../src/shared/Config/GameConfig")
local Grid = require("../../src/shared/Util/Grid")
local LifeSupportConfig = require("../../src/shared/Config/LifeSupportConfig")
local Progression = require("../../src/shared/Util/Progression")
local StructureCatalog = require("../../src/shared/Config/StructureCatalog")
local WearCodec = require("../../src/shared/Util/WearCodec")
local WorldConfig = require("../../src/shared/Config/WorldConfig")

local size = GameConfig.plotCells
local HEX = "^#%x%x%x%x%x%x$"

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

-- The starter bunker, with ways to change it and look at the report.
local function starter()
	local open: { [number]: boolean } = {}
	local brokenIds: { [number]: boolean } = {}
	local openDoors: { [number]: boolean } = {}
	for _, cell in WorldConfig.starterOpenCells do
		open[Grid.toIndex(size, cell.x, cell.y, cell.z)] = true
	end
	local function isOpen(index: number): boolean
		return open[index] == true
	end
	local layout = BunkerLayout.new(isOpen)
	return {
		brokenIds = brokenIds,
		openDoors = openDoors,
		dig = function(x: number, y: number, z: number)
			open[Grid.toIndex(size, x, y, z)] = true
		end,
		put = function(id: string, x: number, y: number, z: number, rotation: number): number
			local problem = layout.placeError(id, x, y, z, rotation)
			assert(not problem, problem)
			local placement = {
				id = layout.nextId(),
				structureId = id,
				x = x,
				y = y,
				z = z,
				rotation = rotation,
				tier = 1,
				paint = 0,
			}
			layout.add(placement)
			return placement.id
		end,
		report = function(): BunkerSystems.Report
			return BunkerSystems.report({
				isOpen = isOpen,
				placements = layout.all(),
				works = function(id: number): boolean
					return not brokenIds[id]
				end,
				isDoorOpen = function(id: number): boolean
					return openDoors[id] == true
				end,
			})
		end,
	}
end

return {
	["the catalog is complete"] = function()
		local rarities = { Common = true, Uncommon = true, Rare = true }
		assert(#DisasterCatalog >= 5)
		for _, disaster in DisasterCatalog do
			local id = disaster.id
			assert(#disaster.displayName > 0 and #disaster.warning > 0 and #disaster.advice > 0, id)
			assert(rarities[disaster.rarity] and disaster.weight > 0, id)
			assert(disaster.severity >= 1 and disaster.severity <= 5, id)
			assert(disaster.preparationSeconds >= 30, `{id} gives too little warning`)
			assert(disaster.activeSeconds > 0 and disaster.recoverySeconds >= 15, id)
			assert(DisasterConfig.vulnerability[disaster.damageKind], id)
			assert(#disaster.checks > 0, `{id} has no checklist`)
			for _, check in disaster.checks do
				assert(BunkerChecks[check.id] and #check.label > 0, `{id} {check.id}`)
			end
			for _, hex in
				{
					disaster.colorHex,
					disaster.sky.ambientHex,
					disaster.sky.cloudHex,
					disaster.sky.airHex,
					disaster.sky.tintHex,
				}
			do
				assert(string.match(hex, HEX), `{id} {hex}`)
			end
			assert(disaster.reward.cash > 0 and disaster.reward.xp > 0, id)
			for materialId in disaster.reward.materials do
				assert(Progression.material(materialId), `{id} {materialId}`)
			end
			assert(disaster.achievement.survive > 0, id)
			assert(fs.isFile(`src/server/Disasters/{id}.luau`), `{id} has no module`)
		end
	end,

	["every kind of damage reaches something, and only real categories are listed"] = function()
		local categories = {}
		for _, structure in StructureCatalog do
			categories[structure.category] = true
		end
		for kind, shares in DisasterConfig.vulnerability do
			local most = 0
			for category, share in shares do
				assert(categories[category] and share > 0, `{kind} {category}`)
				most = math.max(most, share)
			end
			assert(most > 0, kind)
		end
		assert(DisasterRules.vulnerability("Electric", "Furniture") == 0)
	end,

	["disasters are picked by weight, never twice in a row"] = function()
		local seen: { [string]: number } = {}
		for i = 0, 999 do
			local picked = DisasterRules.choose(50, "Blizzard", i / 1000)
			assert(picked.id ~= "Blizzard")
			seen[picked.id] = (seen[picked.id] or 0) + 1
		end
		assert(seen.Thunderstorm > seen.MeteorShower and seen.MeteorShower > 0)
		for i = 0, 99 do
			local picked = DisasterRules.choose(1, nil, i / 100)
			assert(picked.minLevel == 1, `{picked.id} came too early`)
		end
	end,

	["difficulty rises with tier and level, up to a limit"] = function()
		assert(DisasterRules.difficulty(1, 1) == 0.5)
		assert(DisasterRules.difficulty(3, 1) == 1)
		assert(DisasterRules.difficulty(3, 11) > DisasterRules.difficulty(3, 1))
		assert(DisasterRules.difficulty(5, 1000) == DisasterConfig.maxDifficulty)
		assert(#DisasterConfig.difficultyByTier >= 5)
	end,

	["shelter and a whole bunker pay more, and being knocked out still pays"] = function()
		local storm = assert(DisasterRules.get("Thunderstorm"))
		local function cash(survived: boolean, sheltered: boolean, intact: boolean): number
			return DisasterRules.reward(storm, 1, {
				survived = survived,
				sheltered = sheltered,
				intact = intact,
			}).cash
		end
		assert(cash(true, true, true) > cash(true, true, false))
		assert(cash(true, false, false) == storm.reward.cash)
		assert(cash(false, true, true) > 0 and cash(false, true, true) < cash(true, false, false))
		local out = DisasterRules.reward(storm, 1, {
			survived = false,
			sheltered = false,
			intact = false,
		})
		assert(next(out.materials) == nil)
	end,

	["water fills the deepest layer first"] = function()
		local perLayer = { [0] = 3, [1] = 15, [4] = 2 }
		assert(DisasterRules.waterLevel(perLayer, 4, 0) == nil)
		assert(near(DisasterRules.waterLevel(perLayer, 4, 1) :: number, 4.5))
		assert(near(DisasterRules.waterLevel(perLayer, 4, 2) :: number, 2))
		assert(near(DisasterRules.waterLevel(perLayer, 4, 9.5) :: number, 1.5))
		assert(DisasterRules.waterLevel(perLayer, 4, 999) == 0)
	end,

	["a beginner can live through a blizzard underground, but not an expert outside"] = function()
		local blizzard = assert(DisasterRules.get("Blizzard"))
		local tuning = blizzard.tuning
		local easy = DisasterRules.difficulty(1, 1)
		local start = DisasterRules.warmthChange(tuning, tuning.exposedChill * easy, 2, 0, 0)
		assert(100 + start * blizzard.activeSeconds > 0, "froze in the starter room")
		local outside = DisasterRules.warmthChange(tuning, tuning.surfaceChill, 0, 0, 3)
		assert(100 + outside * blizzard.activeSeconds < 0)
		-- A door and two heaters are enough at the hardest.
		local hardest = tuning.sealedChill * DisasterConfig.maxDifficulty
		assert(DisasterRules.warmthChange(tuning, hardest, 2, 2.5, 0) > 0)
	end,

	["a beginner's room does not fill to the ceiling in a flood"] = function()
		local flood = assert(DisasterRules.get("FlashFlood"))
		local report = starter().report()
		local volume = (flood.tuning.inflowBase + report.openCells * flood.tuning.inflowPerCell)
			* DisasterRules.difficulty(1, 1)
			* flood.activeSeconds
		local level = DisasterRules.waterLevel(report.openPerLayer, report.deepestLayer, volume)
		-- A mouth is 4.6 studs above the floor.
		local depth = (2 - (level :: number)) * GameConfig.cellSizeStuds
		assert(depth > 1 and depth < 4.6, `{depth} studs deep`)
	end,

	["one powered pump keeps a second-tier bunker dry enough to keep running"] = function()
		local flood = assert(DisasterRules.get("FlashFlood"))
		local bunker = starter()
		bunker.put("HandCrankGenerator", 6, 1, 6, 0)
		bunker.put("SumpPump", 6, 1, 8, 0)
		local report = bunker.report()
		local rise = (flood.tuning.inflowBase + report.openCells * flood.tuning.inflowPerCell)
				* DisasterRules.difficulty(2, 5)
			- report.drainage
		local level = DisasterRules.waterLevel(
			report.openPerLayer,
			report.deepestLayer,
			math.max(0, rise) * flood.activeSeconds
		)
		-- The crank stands on the same floor, and must not go under.
		local depth = if level then (2 - level) * GameConfig.cellSizeStuds else 0
		assert(depth < LifeSupportConfig.floodedDepthStuds, `{depth} studs deep`)
	end,

	["a closed door seals what is behind it"] = function()
		local bunker = starter()
		assert(bunker.report().sealedCells == 0)
		-- z = 9 is the gap between the starter room and the dig site.
		local door = bunker.put("BlastDoor", 7, 1, 9, 0)
		local report = bunker.report()
		assert(report.isSealed(7, 1, 10) and report.isSealed(6, 1, 10))
		assert(not report.isSealed(7, 1, 7), "sealed the wrong side")
		assert(BunkerChecks.Sealed(report))
		assert(not report.isSealed(0, 20, 0), "solid rock is not a shelter")

		bunker.openDoors[door] = true
		assert(not BunkerChecks.Sealed(bunker.report()))
		bunker.openDoors[door] = nil
		bunker.brokenIds[door] = true
		assert(not BunkerChecks.Sealed(bunker.report()), "a broken door held")
	end,

	["machines run only with power and in repair"] = function()
		local bunker = starter()
		local heater = bunker.put("SpaceHeater", 6, 1, 8, 0)
		assert(bunker.report().heaters == 0, "ran without power")
		local crank = bunker.put("HandCrankGenerator", 6, 1, 6, 0)
		local report = bunker.report()
		assert(report.running[heater] and report.heaters == 1 and #report.machines == 2)
		assert(report.heatAt(7, 1, 7) > 0 and report.heatAt(15, 1, 15) == 0)
		assert(BunkerChecks.Heat(report) and not BunkerChecks.Surge(report))

		bunker.brokenIds[crank] = true
		report = bunker.report()
		assert(report.heaters == 0 and report.broken == 1 and not BunkerChecks.Undamaged(report))
	end,

	["wide ceilings are loose until something holds them"] = function()
		local bunker = starter()
		for x = 1, 7 do
			for z = 1, 7 do
				bunker.dig(x, 10, z)
			end
		end
		local report = bunker.report()
		assert(not report.isSupported(4, 10, 4) and report.isSupported(1, 10, 1))
		assert(not BunkerChecks.Supports(report) and BunkerChecks.Deep(report))
		bunker.put("SupportPillar", 4, 10, 4, 0)
		assert(BunkerChecks.Supports(bunker.report()))
	end,

	["damage survives being saved, by position"] = function()
		local text = WearCodec.encode({ 4, 9, 12 }, { [9] = 7.4, [12] = 30, [4] = 0.2 })
		assert(text == "2:7,3:30", text)
		local wear = WearCodec.decode(text)
		assert(wear[2] == 7 and wear[3] == 30 and wear[1] == nil)
		assert(next(WearCodec.decode("")) == nil and next(WearCodec.decode(nil)) == nil)
		assert(next(WearCodec.decode("nonsense")) == nil)
	end,
}
