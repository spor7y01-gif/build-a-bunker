--!strict
-- Every disaster, what helps against it and how often the player got through it. It reads
-- DisasterCatalog, so a new disaster needs nothing here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DisasterCatalog = require(Shared.Config.DisasterCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local PlayerState = require(script.Parent.Parent.PlayerState)
local CatalogBrowser = require(script.Parent.Parent.Ui.CatalogBrowser)
local Icons = require(script.Parent.Parent.Ui.Icons)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local RARITIES = { "Common", "Uncommon", "Rare" }
local WORST = 5
local HITS: { [string]: string } = {
	Electric = "Machines",
	Water = "Machines, furniture and stores on the floor",
	Quake = "Rooms, pipes and machines",
	Cold = "Pipes, crops and fans",
	Impact = "Everything near the surface",
}

local color = UiTheme.color

return function(tab: MenuPanel.Tab): () -> ()
	local byId: { [string]: DisasterCatalog.Disaster } = {}
	local entries: { CatalogBrowser.Entry } = {}
	for _, disaster in DisasterCatalog do
		byId[disaster.id] = disaster
		table.insert(entries, {
			key = disaster.id,
			title = disaster.displayName,
			colorHex = disaster.colorHex,
			search = `{disaster.displayName} {disaster.warning} {disaster.advice} {disaster.rarity}`,
			picture = function(parent: Instance): GuiObject
				return Icons.new(parent, "Warning", 58, disaster.colorHex)
			end,
		})
	end
	local function survived(id: string): number
		return PlayerState.number(`Stat_survived_{id}`)
	end

	return CatalogBrowser.new(tab.page, {
		hint = "Search disasters",
		entries = entries,
		groupings = {
			{
				label = "rarity",
				groupOf = function(id: string): (string, number)
					return byId[id].rarity, table.find(RARITIES, byId[id].rarity) or 0
				end,
			},
			{
				label = "severity",
				groupOf = function(id: string): (string, number)
					return `Severity {byId[id].severity} of {WORST}`, byId[id].severity
				end,
			},
		},
		filters = {
			{
				label = "Status",
				choices = { "Survived", "Not yet" },
				allows = function(id: string, choice: string): boolean
					return (survived(id) > 0) == (choice == "Survived")
				end,
			},
		},
		statusOf = function(id: string): (string, string)
			local count = survived(id)
			if count > 0 then
				return `Survived {count}x`, color.good
			end
			if PlayerState.number(`Stat_seen_{id}`) > 0 then
				return "Seen, not survived yet", color.warn
			end
			return "Not seen yet", color.muted
		end,
		detailOf = function(id: string): CatalogBrowser.Detail
			local disaster = byId[id]
			local helps: { string } = {}
			for _, check in disaster.checks do
				table.insert(helps, check.label)
			end
			local goal = disaster.achievement
			return {
				title = disaster.displayName,
				tag = `{disaster.rarity}, severity {disaster.severity} of {WORST}`,
				colorHex = disaster.colorHex,
				text = `{disaster.warning} {disaster.advice}`,
				facts = {
					{ label = "What helps", value = table.concat(helps, ". ") },
					{ label = "It hits", value = HITS[disaster.damageKind] },
					{
						label = "Time",
						value = `{disaster.preparationSeconds} s to prepare, then {disaster.activeSeconds} s`,
					},
					{
						label = "Comes",
						value = if disaster.minLevel > 1
							then `Once someone here is level {disaster.minLevel}`
							else "From the start",
					},
					{
						label = "Trophy",
						value = if PlayerState.number(`Stat_intact_{id}`) > 0
							then "Yours. Build it from the catalog and show it off."
							else "Survive it with nothing broken to unlock one for your bunker.",
					},
					{ label = "Reward", value = PlayerState.rewardText(disaster.reward) },
					{
						label = goal.displayName,
						value = `{math.min(goal.survive, survived(id))}/{goal.survive} survived. {PlayerState.rewardText(
							goal.reward
						)}`,
					},
				},
			}
		end,
	})
end
