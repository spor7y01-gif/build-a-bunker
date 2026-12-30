--!strict
-- Every item in the game. What it shows comes from ItemIndex, which reads the catalogs, so new items need
-- nothing here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UiTheme = require(Shared.Config.UiTheme)
local ItemIndex = require(Shared.Util.ItemIndex)
local BunkerMirror = require(script.Parent.Parent.BunkerMirror)
local BunkerReadings = require(script.Parent.Parent.BunkerReadings)
local PlayerState = require(script.Parent.Parent.PlayerState)
local CatalogBrowser = require(script.Parent.Parent.Ui.CatalogBrowser)
local ItemPicture = require(script.Parent.Parent.Ui.ItemPicture)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

type Status = "Owned" | "Available" | "Locked"
type Standing = { status: Status, words: string }

local STATUSES: { string } = { "Owned", "Available", "Locked" }

local color = UiTheme.color
local rarityColors = UiTheme.rarity :: any
local STATUS_COLORS: { [string]: string } =
	{ Owned = color.good, Available = color.text, Locked = color.muted }

local localPlayer = Players.LocalPlayer

return function(tab: MenuPanel.Tab): () -> ()
	local items: { [string]: ItemIndex.Item } = {}
	local entries: { CatalogBrowser.Entry } = {}
	local subcategoryOrder: { [string]: number } = {}
	local orderCount = 0
	for _, item in ItemIndex.all() do
		items[item.key] = item
		table.insert(entries, {
			key = item.key,
			title = item.displayName,
			colorHex = rarityColors[item.rarity],
			search = `{item.displayName} {item.description} {item.category} {item.subcategory} {item.rarity}`,
			picture = function(parent: Instance): GuiObject
				return ItemPicture.new(parent, item.kind, item.id)
			end,
		})
		local group = `{item.category}: {item.subcategory}`
		if not subcategoryOrder[group] then
			orderCount += 1
			subcategoryOrder[group] = (table.find(ItemIndex.categories, item.category) or 0) * 100
				+ orderCount
		end
	end

	-- Worked out once for each refresh, because each card, filter and group asks for it.
	local standing: { [string]: Standing } = {}
	local function assess()
		local built: { [string]: number } = {}
		local plotId = BunkerReadings.ownPlot()
		local contents = if plotId then BunkerReadings.contents(plotId) else nil
		local structures = contents and contents:FindFirstChild("Structures")
		for _, model in if structures then structures:GetChildren() else {} do
			local id = model:GetAttribute("StructureId") :: string
			built[id] = (built[id] or 0) + 1
		end
		local mirror = if plotId then BunkerMirror.get(plotId) else nil
		for key, item in items do
			local status: Status, words = "Locked", "Locked"
			if item.kind == "Structure" then
				local count = built[item.id]
				if count then
					status, words = "Owned", `{count} built`
				elseif mirror and mirror.isUnlocked(item.id) then
					status, words = "Available", "Can build"
				end
			elseif item.kind == "Tool" then
				local level = localPlayer:GetAttribute(`Tool_{item.id}`)
				if level then
					status, words = "Owned", `Level {level}`
				elseif PlayerState.level() >= item.unlockOrder - 100 then
					status, words = "Available", "Can buy"
				end
			else
				local count = PlayerState.carried(item.id)
				local reached = math.max(1, PlayerState.number("Stat_deepestLayer"))
				if count > 0 then
					status, words = "Owned", `You have {count}`
				elseif reached > item.unlockOrder - 100 then
					status, words = "Available", "None"
				else
					words = "Deeper down"
				end
			end
			standing[key] = { status = status, words = words }
		end
	end
	assess()

	local refresh = CatalogBrowser.new(tab.page, {
		hint = "Search items",
		entries = entries,
		groupings = {
			{
				label = "category",
				groupOf = function(key: string): (string, number)
					local group = `{items[key].category}: {items[key].subcategory}`
					return group, subcategoryOrder[group]
				end,
			},
			{
				label = "rarity",
				groupOf = function(key: string): (string, number)
					local rarity = items[key].rarity
					return rarity, table.find(ItemIndex.rarities, rarity) or 0
				end,
			},
			{
				label = "unlock",
				groupOf = function(key: string): (string, number)
					return items[key].unlock, items[key].unlockOrder
				end,
			},
			{
				label = "ownership",
				groupOf = function(key: string): (string, number)
					local status = standing[key].status
					return status, table.find(STATUSES, status) or 0
				end,
			},
		},
		filters = {
			{
				label = "Type",
				choices = ItemIndex.categories,
				allows = function(key: string, choice: string): boolean
					return items[key].category == choice
				end,
			},
			{
				label = "Rarity",
				choices = ItemIndex.rarities,
				allows = function(key: string, choice: string): boolean
					return items[key].rarity == choice
				end,
			},
			{
				label = "Status",
				choices = STATUSES,
				allows = function(key: string, choice: string): boolean
					return standing[key].status == choice
				end,
			},
		},
		statusOf = function(key: string): (string, string)
			local now = standing[key]
			return now.words, STATUS_COLORS[now.status]
		end,
		detailOf = function(key: string): CatalogBrowser.Detail
			local item = items[key]
			local facts = { { label = "Unlock", value = item.unlock } }
			table.move(item.facts, 1, #item.facts, 2, facts)
			return {
				title = item.displayName,
				tag = `{item.rarity}. {item.category}, {string.lower(item.subcategory)}`,
				colorHex = rarityColors[item.rarity],
				text = item.description,
				facts = facts,
			}
		end,
	})
	return function()
		assess()
		refresh()
	end
end
