--!strict
local DisasterCatalog = require("../../src/shared/Config/DisasterCatalog")
local InterfaceScale = require("../../src/shared/Util/InterfaceScale")
local ItemIndex = require("../../src/shared/Util/ItemIndex")
local LeaderboardConfig = require("../../src/shared/Config/LeaderboardConfig")
local MaterialCatalog = require("../../src/shared/Config/MaterialCatalog")
local PlayerSchema = require("../../src/server/Data/PlayerSchema")
local Ranking = require("../../src/shared/Util/Ranking")
local RemoteDefinitions = require("../../src/shared/Net/RemoteDefinitions")
local SettingsCatalog = require("../../src/shared/Config/SettingsCatalog")
local SettingsRules = require("../../src/shared/Util/SettingsRules")
local StructureCatalog = require("../../src/shared/Config/StructureCatalog")
local ToolCatalog = require("../../src/shared/Config/ToolCatalog")
local UiTheme = require("../../src/shared/Config/UiTheme")

local color = UiTheme.color

local function luminance(hex: string): number
	local function channel(from: number): number
		local value = tonumber(string.sub(hex, from, from + 1), 16) :: number / 255
		return if value <= 0.03928 then value / 12.92 else ((value + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * channel(2) + 0.7152 * channel(4) + 0.0722 * channel(6)
end

-- As WCAG defines it. 4.5 is enough for normal text.
local function contrast(a: string, b: string): number
	local one, two = luminance(a), luminance(b)
	return (math.max(one, two) + 0.05) / (math.min(one, two) + 0.05)
end

return {
	["text can be read on every surface"] = function()
		local words = {
			color.text,
			color.muted,
			color.heading,
			color.good,
			color.warn,
			color.bad,
			color.info,
		}
		for _, rarity in UiTheme.rarity do
			table.insert(words, rarity)
		end
		for _, disaster in DisasterCatalog do
			table.insert(words, disaster.colorHex)
		end
		for _, surface in { color.sunken, color.surface, color.raised } do
			for _, word in words do
				local ratio = contrast(word, surface)
				assert(ratio >= 4.5, `{word} on {surface} is only {ratio}`)
			end
		end
		assert(contrast(color.text, color.badFill) >= 4.5)
	end,

	["buttons can be read, and stand out"] = function()
		for _, fill in { color.accent, color.positive, color.neutral, color.quiet, color.disabled } do
			assert(contrast(color.onBright, fill) >= 4.5, fill)
			assert(contrast(fill, color.raised) >= 3, fill)
		end
	end,

	["no text style is too small"] = function()
		for name, size in UiTheme.text do
			assert(size >= UiTheme.smallestText, name)
		end
	end,

	["the interface fits every screen at every size"] = function()
		local screens = {
			{ 568, 320 }, -- The smallest phone, on its side and upright.
			{ 320, 568 },
			{ 667, 339 },
			{ 375, 631 },
			{ 1024, 768 },
			{ 1366, 768 },
			{ 1920, 1080 },
			{ 3840, 2160 },
		}
		for _, size in screens do
			for _, tenFoot in { false, true } do
				local last = 0
				for _, choice in (SettingsRules.get("TextSize") :: any).choices do
					local factor = InterfaceScale.factor(size[1], size[2], tenFoot, choice.value)
					assert(factor >= last, "a larger choice made it smaller")
					last = factor
					assert(size[1] / factor >= 320, `{size[1]} wide leaves too little`)
					assert(size[2] / factor >= 289, `{size[2]} high leaves too little`)
				end
			end
		end
		assert(InterfaceScale.factor(667, 339, false, 1) == 1)
		assert(InterfaceScale.factor(1920, 1080, false, 1) > 1.2)
		assert(
			InterfaceScale.factor(1920, 1080, true, 1) > InterfaceScale.factor(1920, 1080, false, 1)
		)
		-- Before the first frame.
		assert(InterfaceScale.factor(0, 0, false, 1) == 1)
	end,

	["the index holds every item of every catalog once"] = function()
		local items = ItemIndex.all()
		assert(#items == #StructureCatalog + #ToolCatalog + #MaterialCatalog)
		local seen: { [string]: boolean } = {}
		for _, item in items do
			assert(not seen[item.key], item.key)
			seen[item.key] = true
			assert(table.find(ItemIndex.categories, item.category), item.category)
			assert(table.find(ItemIndex.rarities, item.rarity), item.rarity)
			assert(#item.displayName > 0 and #item.description > 0, item.key)
			assert(#item.subcategory > 0 and #item.unlock > 0 and #item.facts > 0, item.key)
		end
	end,

	["search needs every word, in any order and case"] = function()
		assert(ItemIndex.matches("Vent Fan. Moves air", ""))
		assert(ItemIndex.matches("Vent Fan. Moves air", "AIR vent"))
		assert(not ItemIndex.matches("Vent Fan. Moves air", "vent water"))
		-- Lua's patterns mean nothing here.
		assert(not ItemIndex.matches("Vent Fan", "%a+") and not ItemIndex.matches("Vent", "["))
	end,

	["settings have unique ids and defaults that are allowed"] = function()
		local seen: { [string]: boolean } = {}
		for _, setting in SettingsCatalog do
			assert(not seen[setting.id], setting.id)
			seen[setting.id] = true
			assert(SettingsRules.isValid(setting.id, setting.default), setting.id)
		end
	end,

	["only known settings and values are accepted"] = function()
		local validate = RemoteDefinitions.SetSetting.validate
		assert(validate("CameraShake", false) and validate("EffectsVolume", 0.5))
		for _, bad in { 1, "true", {}, 0 / 0 } :: { any } do
			assert(not validate("CameraShake", bad))
		end
		for _, bad in { 0.51, 5, -1, 0 / 0, math.huge, true, "1" } :: { any } do
			assert(not validate("EffectsVolume", bad))
		end
		assert(not validate("Cash", 5) and not validate() and not validate("CameraShake"))
		assert(not validate("CameraShake", true, true))
	end,

	["a setting that no longer makes sense falls back"] = function()
		assert(SettingsRules.read({ EffectsVolume = 0.25 }, "EffectsVolume") == 0.25)
		assert(SettingsRules.read({ EffectsVolume = 0.33 }, "EffectsVolume") == 1)
		assert(SettingsRules.read({}, "ShowTips") == true)
		assert(SettingsRules.read({ ShowTips = false }, "ShowTips") == false)
	end,

	["version 5 gets settings and keeps the rest"] = function()
		local old: any = PlayerSchema.newPlayer(40, "RustyShovel", 3)
		old.version = 5
		old.settings = nil
		old.xp = 12
		assert(PlayerSchema.migrate(old))
		assert(type(old.settings) == "table" and next(old.settings) == nil)
		assert(old.xp == 12 and old.cash == 40 and old.bunkers[1].seed == 3)
	end,

	["equal scores share a rank"] = function()
		local ranked = Ranking.sort({
			{ userId = 1, name = "Cy", score = 5 },
			{ userId = 2, name = "Al", score = 9 },
			{ userId = 3, name = "Bo", score = 5 },
			{ userId = 4, name = "Di", score = 1 },
		})
		local order: { string } = {}
		for _, entry in ranked do
			table.insert(order, `{entry.rank}{entry.name}`)
		end
		assert(table.concat(order, " ") == "1Al 2Bo 2Cy 4Di", table.concat(order, " "))
		assert(#Ranking.sort({}) == 0)
		local ids: { [string]: boolean } = {}
		for _, board in LeaderboardConfig do
			assert(not ids[board.id], board.id)
			ids[board.id] = true
		end
	end,
}
