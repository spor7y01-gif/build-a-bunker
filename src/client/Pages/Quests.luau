--!strict
-- What to do next: the current goal, today's reward and the achievements that are closest.
--
-- Phase 8 adds daily and weekly quests. When its service publishes them, add their rows between today's
-- reward and the achievements, and take out the note.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local UiTheme = require(Shared.Config.UiTheme)
local NetworkController = require(script.Parent.Parent.Controllers.NetworkController)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local MOST_CLOSE = 4

local color = UiTheme.color
local localPlayer = Players.LocalPlayer
local number = PlayerState.number

type Close = { goal: ProgressionConfig.Goal, share: number }

return function(tab: MenuPanel.Tab): () -> ()
	tab.heading("Your next step")
	local step = tab.row("Step", nil, {})
	tab.heading("Today")
	local daily = tab.row("Daily", nil, {
		{
			name = "Claim",
			colorHex = color.positive,
			press = function()
				NetworkController.send("ClaimDaily")
			end,
		},
	})
	tab.note("Daily and weekly quests are not open yet.").Name = "QuestsNote"
	tab.heading("Almost there")
	local rows: { MenuPanel.Row } = {}
	for index = 1, MOST_CLOSE do
		rows[index] = tab.row(`Close{index}`, nil, {})
	end

	return function()
		local steps = ProgressionConfig.tutorial
		local index = number("TutorialStep")
		local goal = steps[index]
		if goal then
			local value = math.min(goal.goal, number(`Stat_{goal.stat}`))
			step.setText(
				`{index} of {#steps}: {goal.displayName}`,
				`{goal.description} {value}/{goal.goal}. Reward: {PlayerState.rewardText(
					goal.reward
				)}.`
			)
			step.setProgress(value / goal.goal, color.good)
		else
			step.setText(
				"You finished every first step",
				"Upgrade your bunker, dig deeper and get ready for the next disaster."
			)
			step.setProgress(nil)
		end

		local rewards = ProgressionConfig.dailyRewards
		local reward = rewards[number("DailyClaims") % #rewards + 1]
		local ready = PlayerState.dailyIsReady()
		daily.setText(
			if ready then "Daily reward" else "Tomorrow's reward",
			`{PlayerState.rewardText(reward)}. Missing a day loses nothing.`
		)
		daily.setButton("Claim", if ready then "Claim" else nil, true)

		local close: { Close } = {}
		for _, entry in ProgressionConfig.achievements do
			if localPlayer:GetAttribute(`Achievement_{entry.id}`) ~= true then
				table.insert(close, {
					goal = entry,
					share = math.min(1, number(`Stat_{entry.stat}`) / entry.goal),
				})
			end
		end
		table.sort(close, function(a: Close, b: Close): boolean
			return if a.share ~= b.share then a.share > b.share else a.goal.id < b.goal.id
		end)
		for place, row in rows do
			local entry = close[place]
			row.setVisible(entry ~= nil)
			if entry then
				local found = entry.goal
				row.setText(
					found.displayName,
					`{found.description}: {PlayerState.commas(number(`Stat_{found.stat}`))}/{PlayerState.commas(
						found.goal
					)}. {PlayerState.rewardText(found.reward)}`
				)
				row.setProgress(entry.share, color.good)
			end
		end
	end
end
