--!strict
-- Every achievement by collection, how far along each is, and what it gives. A finished collection pays
-- once more.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local UiTheme = require(Shared.Config.UiTheme)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local SHOWS = { "Everything", "Still to do", "Done" }

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

return function(tab: MenuPanel.Tab): () -> ()
	local show = 1
	local update: () -> ()
	local summary = tab.row("Summary", nil, {
		{
			name = "Show",
			colorHex = color.neutral,
			press = function()
				show = show % #SHOWS + 1
				update()
			end,
		},
	})
	local rows: { [string]: MenuPanel.Row } = {}
	local headings: { [string]: TextLabel } = {}
	local sets: { [string]: MenuPanel.Row } = {}
	for _, collection in ProgressionConfig.collections do
		headings[collection.id] = tab.heading(collection.displayName)
		sets[collection.id] = tab.row(`Set_{collection.id}`, color.line, {})
		for _, entry in ProgressionConfig.achievements do
			if entry.collection == collection.id then
				rows[entry.id] = tab.row(entry.id, color.line, {})
			end
		end
	end

	update = function()
		local doneCount = 0
		local done: { [string]: number } = {}
		local all: { [string]: number } = {}
		local visible: { [string]: boolean } = {}
		for _, entry in ProgressionConfig.achievements do
			local row = rows[entry.id]
			local isDone = localPlayer:GetAttribute(`Achievement_{entry.id}`) == true
			local value = math.min(entry.goal, PlayerState.number(`Stat_{entry.stat}`))
			local set = entry.collection
			all[set] = (all[set] or 0) + 1
			if isDone then
				doneCount += 1
				done[set] = (done[set] or 0) + 1
			end
			local isShown = show == 1 or (show == 3) == isDone
			visible[set] = visible[set] or isShown
			row.setVisible(isShown)
			row.setSwatch(if isDone then color.good else color.line)
			row.setText(
				if isDone then `{entry.displayName} (done)` else entry.displayName,
				if isDone
					then entry.description
					else `{entry.description}: {PlayerState.commas(value)}/{PlayerState.commas(
						entry.goal
					)}. {PlayerState.rewardText(entry.reward)}`
			)
			row.setProgress(if isDone then nil else value / entry.goal, color.good)
		end
		for _, collection in ProgressionConfig.collections do
			local id = collection.id
			local have, total = done[id] or 0, all[id] or 0
			local complete = have >= total
			headings[id].Visible = visible[id] == true
			sets[id].setVisible(visible[id] == true)
			sets[id].setSwatch(if complete then color.good else color.heading)
			sets[id].setText(
				if complete
					then `{collection.displayName} collection complete`
					else `{have} of {total} in this collection`,
				if complete
					then collection.description
					else `{collection.description}. All of them: {PlayerState.rewardText(
						collection.reward
					)}`
			)
			sets[id].setProgress(if complete then nil else have / total, color.accent)
		end
		local total = #ProgressionConfig.achievements
		summary.setText(`{doneCount} of {total} done`, `Showing: {SHOWS[show]}`)
		summary.setButton("Show", SHOWS[show % #SHOWS + 1], true)
		summary.setProgress(doneCount / total, color.accent)
	end
	return update
end
