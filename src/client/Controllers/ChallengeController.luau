--!strict
-- The card that counts a contest or a practice drill while the player is in one, and how it ended. It
-- takes the place of the goal card for that time.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ContestCatalog = require(Shared.Config.ContestCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local PlayerState = require(script.Parent.Parent.PlayerState)
local Layers = require(script.Parent.Parent.Ui.Layers)
local Widgets = require(script.Parent.Parent.Ui.Widgets)
local HudController = require(script.Parent.HudController)
local NetworkController = require(script.Parent.NetworkController)

local REFRESH_SECONDS = 0.25
local RESULT_SECONDS = 9

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

local ChallengeController = { Name = "ChallengeController" }

local function contestOf(id: any): ContestCatalog.Contest?
	for _, contest in ContestCatalog.contests do
		if contest.id == id then
			return contest
		end
	end
	return nil
end

local function left(endsAt: any): number
	return if type(endsAt) == "number"
		then math.max(0, endsAt - Workspace:GetServerTimeNow())
		else 0
end

local function clock(seconds: number): string
	local whole = math.ceil(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

function ChallengeController.Start()
	local gui, root = Widgets.screen(localPlayer:WaitForChild("PlayerGui"), "Challenge")
	gui.Enabled = false
	local card = Widgets.panel(root, "Card")
	card.AnchorPoint = Vector2.new(0, 0.5)
	card.Position = UDim2.new(0, 12, 0.45, 0)
	card.Size = UDim2.fromOffset(220, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.padding(card, 12, 10)
	Widgets.column(card, 4)
	local title = Widgets.line(card, 1, UiTheme.text.label, "Bold", color.heading)
	local score = Widgets.line(card, 2, UiTheme.text.title, "Bold")
	local detail = Widgets.line(card, 3, UiTheme.text.small)
	local bar = Widgets.bar(card, 6)
	bar.track.LayoutOrder = 4

	local contestState = ReplicatedStorage:WaitForChild("Contest")
	local function refresh()
		local drill = localPlayer:GetAttribute("DrillPhase")
		local points = localPlayer:GetAttribute("ContestScore")
		local contest = contestOf(contestState:GetAttribute("ContestId"))
		if drill then
			local seconds = left(localPlayer:GetAttribute("DrillEndsAt"))
			local isHold = drill == "Hold"
			title.Text = "Practice drill"
			score.Text = clock(seconds)
			detail.Text = if isHold
				then "You are safe in here. Stay behind the door."
				else "The siren sounds! Go down the stairs and shut a Blast Door behind you."
			bar.set(
				seconds
					/ (
						if isHold
							then ContestCatalog.drillHoldSeconds
							else ContestCatalog.drillWarningSeconds
					),
				if isHold then color.good else color.accent
			)
		elseif points and contest then
			local phase = contestState:GetAttribute("Phase")
			local seconds = left(contestState:GetAttribute("EndsAt"))
			title.Text = `{contest.displayName}, {clock(seconds)}`
			if phase == "Joining" then
				score.Text = "Get ready"
				detail.Text = contest.description
				bar.set(seconds / ContestCatalog.joinSeconds, color.accent)
			else
				score.Text = `{points} {contest.unit}`
				local leader = contestState:GetAttribute("Leader")
				local best = PlayerState.number(`Stat_best_{contest.id}`)
				detail.Text = (if leader then `First: {leader}. ` else "")
					.. (if best > 0 then `Your best: {best}` else "")
				bar.set(seconds / contest.seconds, color.good)
			end
		end
		local isOn = drill ~= nil or (points ~= nil and contest ~= nil)
		Layers.set("Challenge", isOn)
		gui.Enabled = isOn
			and not Layers.isOpen("Menu")
			and not Layers.isOpen("Title")
			and not Layers.isOpen("Trade")
	end
	Layers.Changed:Connect(refresh)
	localPlayer.AttributeChanged:Connect(refresh)

	NetworkController.listen("ContestResult", function(result: any)
		local contest = contestOf(result.contestId)
		if not contest then
			return
		end
		local place = if #result.places > 1
			then `Place {result.rank} of {#result.places} with`
			else "You got"
		local ending = if result.isBest
			then "A new best!"
			elseif result.score < contest.least then `It takes {contest.least} for a reward.`
			else `Your best is {result.best}.`
		HudController.say(
			`{contest.displayName}: {place} {result.score} {contest.unit}. {ending}`
				.. (if result.rewardText then ` + {result.rewardText}` else ""),
			"Good",
			RESULT_SECONDS
		)
	end)
	task.spawn(function()
		while true do
			refresh()
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return ChallengeController
