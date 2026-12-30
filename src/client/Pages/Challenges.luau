--!strict
-- What players may take on when they like: a practice drill, contests and hard mode.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ContestCatalog = require(Shared.Config.ContestCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local NetworkController = require(script.Parent.Parent.Controllers.NetworkController)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

-- `close` puts the menu away, because a drill and a contest start at once.
return function(close: () -> ()): (tab: MenuPanel.Tab) -> () -> ()
	return function(tab: MenuPanel.Tab): () -> ()
		tab.heading("Practice drill")
		local drill = tab.row("Drill", nil, {
			{
				name = "Start",
				colorHex = color.accent,
				press = function()
					NetworkController.send("StartDrill")
					close()
				end,
			},
		})
		tab.heading("Contests")
		local rows: { MenuPanel.Row } = {}
		for index, contest in ContestCatalog.contests do
			rows[index] = tab.row(contest.id, nil, {
				{
					name = "Start",
					colorHex = color.accent,
					press = function()
						local running = ReplicatedStorage:FindFirstChild("Contest")
						if running and running:GetAttribute("Phase") == "Joining" then
							NetworkController.send("JoinContest")
						else
							NetworkController.send("StartContest", contest.id)
						end
						close()
					end,
				},
			})
		end
		tab.note("Everyone on the server can join. Alone, you play against your own best.")
		tab.heading("Hard mode")
		local hard = tab.row("HardMode", nil, {
			{
				name = "Change",
				colorHex = color.neutral,
				press = function()
					NetworkController.send(
						"SetHardMode",
						localPlayer:GetAttribute("HardMode") ~= true
					)
				end,
			},
		})

		return function()
			local practicing = localPlayer:GetAttribute("DrillPhase") ~= nil
			drill.setText(
				if practicing then "The drill is on" else "Practice for a disaster",
				`You get {ContestCatalog.drillWarningSeconds} seconds to go down and shut a Blast Door, `
					.. `and stay behind it for {ContestCatalog.drillHoldSeconds}. Nothing can go wrong.`
			)
			drill.setButton("Start", if practicing then nil else "Start", true)

			local running = ReplicatedStorage:FindFirstChild("Contest")
			local phase = if running then running:GetAttribute("Phase") else "Idle"
			local id = if running then running:GetAttribute("ContestId") else nil
			local endsAt = if running then running:GetAttribute("EndsAt") else nil
			local left = if type(endsAt) == "number"
				then math.max(0, math.ceil(endsAt - Workspace:GetServerTimeNow()))
				else 0
			local joined = localPlayer:GetAttribute("ContestScore") ~= nil
			for index, contest in ContestCatalog.contests do
				local best = PlayerState.number(`Stat_best_{contest.id}`)
				rows[index].setText(
					contest.displayName,
					`{contest.description} {if best > 0
						then `Your best: {best} {contest.unit}. `
						else ""}From {contest.least}: {PlayerState.rewardText(contest.reward)}, and more for the winner.`
				)
				local isThis = id == contest.id
				rows[index].setButton(
					"Start",
					if isThis and phase == "Joining"
						then (if joined then "Joined" else `Join ({left} s)`)
						elseif isThis then "Running"
						elseif phase == "Resting" then `In {left} s`
						else "Start",
					(phase == "Idle") or (isThis and phase == "Joining" and not joined)
				)
			end

			local on = localPlayer:GetAttribute("HardMode") == true
			hard.setText(
				`Hard mode: {if on then "on" else "off"}`,
				`Disasters hit you and your bunker {ContestCatalog.hardFactor} times as hard, and pay that much more. `
					.. "Only for you, from the next disaster on."
			)
			hard.setButton(
				"Change",
				if on then "Turn off" else "Turn on",
				true,
				if on then color.positive else color.neutral
			)
		end
	end
end
