--!strict
-- Every achievement, how far along each is, and what it gives.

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
	for _, entry in ProgressionConfig.achievements do
		rows[entry.id] = tab.row(entry.id, color.line, {})
	end

	update = function()
		local doneCount = 0
		for _, entry in ProgressionConfig.achievements do
			local row = rows[entry.id]
			local done = localPlayer:GetAttribute(`Achievement_{entry.id}`) == true
			local value = math.min(entry.goal, PlayerState.number(`Stat_{entry.stat}`))
			if done then
				doneCount += 1
			end
			row.setVisible(show == 1 or (show == 3) == done)
			row.setSwatch(if done then color.good else color.line)
			row.setText(
				if done then `{entry.displayName} (done)` else entry.displayName,
				if done
					then entry.description
					else `{entry.description}: {PlayerState.commas(value)}/{PlayerState.commas(
						entry.goal
					)}. {PlayerState.rewardText(entry.reward)}`
			)
			row.setProgress(if done then nil else value / entry.goal, color.good)
		end
		local total = #ProgressionConfig.achievements
		summary.setText(`{doneCount} of {total} done`, `Showing: {SHOWS[show]}`)
		summary.setButton("Show", SHOWS[show % #SHOWS + 1], true)
		summary.setProgress(doneCount / total, color.accent)
	end
	return update
end
