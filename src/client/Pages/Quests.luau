--!strict
-- What to do next: the current goal, today's reward, the quests of today and this week, and the
-- achievements that are closest.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local QuestCatalog = require(Shared.Config.QuestCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local QuestRules = require(Shared.Util.QuestRules)
local NetworkController = require(script.Parent.Parent.Controllers.NetworkController)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local MOST_CLOSE = 4

local color = UiTheme.color
local localPlayer = Players.LocalPlayer
local number = PlayerState.number

type Close = { goal: ProgressionConfig.Goal, share: number }

local function timeText(seconds: number): string
	local hours = math.floor(seconds / 3600)
	if hours >= 48 then
		return `{hours // 24} days`
	end
	return if hours > 0 then `{hours} h` else `{math.ceil(seconds / 60)} min`
end

return function(tab: MenuPanel.Tab): () -> ()
	tab.heading("Your next step")
	local step = tab.row("Step", nil, {
		{
			name = "Skip",
			colorHex = color.neutral,
			press = function()
				NetworkController.send("SkipTutorial")
			end,
		},
		{
			name = "Resume",
			colorHex = color.neutral,
			press = function()
				NetworkController.send("ResumeTutorial")
			end,
		},
	})
	tab.heading("Daily reward")
	local daily = tab.row("Daily", nil, {
		{
			name = "Claim",
			colorHex = color.positive,
			press = function()
				NetworkController.send("ClaimDaily")
			end,
		},
	})

	-- The rows for one list of quests. `letter` is the one QuestService uses.
	local function questRows(letter: string, most: number, canSwap: boolean): () -> number
		local rows: { MenuPanel.Row } = {}
		for index = 1, most do
			rows[index] = tab.row(`Quest{letter}{index}`, color.line, {
				{
					name = "Swap",
					colorHex = color.neutral,
					press = function()
						NetworkController.send("SwapQuest", index)
					end,
				},
			})
		end
		return function(): number
			local shown = 0
			local best = math.max(1, number("Bunker1Tier"), number("Bunker2Tier"))
			local swapped = number("QuestSwapDay") == QuestRules.day(os.time())
			for index, row in rows do
				local quest, progress, done =
					QuestRules.decode(localPlayer:GetAttribute(`Quest_{letter}{index}`))
				row.setVisible(quest ~= nil)
				if quest then
					shown += 1
					row.setSwatch(if done then color.good else color.line)
					local value = math.min(progress, quest.goal)
					row.setText(
						if done then `{quest.displayName} (done)` else quest.displayName,
						if done
							then quest.description
							else `{quest.description} {PlayerState.commas(value)}/{PlayerState.commas(
								quest.goal
							)}. {PlayerState.rewardText(QuestRules.reward(quest, best))}`
					)
					row.setProgress(if done then nil else value / quest.goal, color.good)
					row.setButton(
						"Swap",
						if canSwap and not done and not swapped then "Swap" else nil,
						true
					)
				end
			end
			return shown
		end
	end

	local today = tab.heading("Today's quests")
	local updateDaily = questRows("D", QuestCatalog.dailyCount, true)
	local week = tab.heading("This week's quests")
	local updateWeekly = questRows("W", QuestCatalog.weeklyCount, false)
	local extra = tab.heading("Extra quests, until you finish them")
	local updateExtra = questRows("X", 12, false)
	tab.note(
		"Quests pay by themselves when you finish them. You can swap one daily quest each day. "
			.. "Missing a day or a week never costs you anything."
	)
	tab.heading("Almost there")
	local close: { MenuPanel.Row } = {}
	for index = 1, MOST_CLOSE do
		close[index] = tab.row(`Close{index}`, nil, {})
	end

	return function()
		local steps = ProgressionConfig.tutorial
		local index = number("TutorialStep")
		local goal = steps[index]
		local skipped = localPlayer:GetAttribute("TutorialSkipped") == true
		step.setButton("Skip", if goal then "Skip tutorial" else nil, true)
		step.setButton("Resume", if skipped then "Take it up again" else nil, true)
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
				if skipped then "You skipped the first steps" else "You finished every first step",
				if skipped
					then "Play on as you like. You can go back to them whenever you want."
					else "Upgrade your bunker, dig deeper and get ready for the next disaster."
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

		local now = os.time()
		today.Text = `Today's quests, {timeText(QuestRules.secondsLeftToday(now))} left`
		week.Text = `This week's quests, {timeText(QuestRules.secondsLeftThisWeek(now))} left`
		updateDaily()
		updateWeekly()
		extra.Visible = updateExtra() > 0

		local found: { Close } = {}
		for _, entry in ProgressionConfig.achievements do
			if localPlayer:GetAttribute(`Achievement_{entry.id}`) ~= true then
				table.insert(found, {
					goal = entry,
					share = math.min(1, number(`Stat_{entry.stat}`) / entry.goal),
				})
			end
		end
		table.sort(found, function(a: Close, b: Close): boolean
			return if a.share ~= b.share then a.share > b.share else a.goal.id < b.goal.id
		end)
		for place, row in close do
			local entry = found[place]
			row.setVisible(entry ~= nil)
			if entry then
				local achievement = entry.goal
				row.setText(
					achievement.displayName,
					`{achievement.description}: {PlayerState.commas(
						number(`Stat_{achievement.stat}`)
					)}/{PlayerState.commas(achievement.goal)}. {PlayerState.rewardText(
						achievement.reward
					)}`
				)
				row.setProgress(entry.share, color.good)
			end
		end
	end
end
