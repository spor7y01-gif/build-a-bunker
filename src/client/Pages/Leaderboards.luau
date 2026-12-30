--!strict
-- Ranks the players on this server, on every server, or among friends. This server comes from the stats
-- on each player. The other two are asked from LeaderboardService when somebody looks at them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LeaderboardConfig = require(Shared.Config.LeaderboardConfig)
local UiTheme = require(Shared.Config.UiTheme)
local Ranking = require(Shared.Util.Ranking)
local NetworkController = require(script.Parent.Parent.Controllers.NetworkController)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

type Answer = { entries: { Ranking.Ranked }?, at: number }

local MEDALS = { "#FFD36B", "#D3DAE2", "#E0A070" }
local SCOPES = { "This server", "All servers", "Friends" }
-- The server keeps a board for a while as well, so asking more often shows nothing new.
local ASK_AGAIN_SECONDS = 60
local MOST_ROWS = 50

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

-- `openProfile` shows the profile of a player who is here.
return function(openProfile: (player: Player) -> ()): (tab: MenuPanel.Tab) -> () -> ()
	return function(tab: MenuPanel.Tab): () -> ()
		local board, scope = 1, 1
		local update: () -> ()
		local answers: { [string]: Answer } = {}
		local askedAt: { [string]: number } = {}
		local function turn(by: number)
			board = (board - 1 + by) % #LeaderboardConfig + 1
			update()
		end
		local choice = tab.row("Board", nil, {
			{
				name = "Before",
				colorHex = color.neutral,
				press = function()
					turn(-1)
				end,
			},
			{
				name = "Next",
				colorHex = color.neutral,
				press = function()
					turn(1)
				end,
			},
			{
				name = "Scope",
				colorHex = color.accent,
				press = function()
					scope = scope % #SCOPES + 1
					update()
				end,
			},
		})
		local rows: { MenuPanel.Row } = {}
		local shown: { Ranking.Ranked } = {}
		local note = tab.note("")
		note.LayoutOrder = 1000

		local function addRow(index: number): MenuPanel.Row
			return tab.row(`Place{index}`, nil, {
				{
					name = "Profile",
					colorHex = color.neutral,
					press = function()
						local entry = shown[index]
						local player = if entry
							then Players:GetPlayerByUserId(entry.userId)
							else nil
						if player then
							openProfile(player)
						end
					end,
				},
			})
		end

		-- What there is to show, and a line about it.
		local function read(current: LeaderboardConfig.Board): ({ Ranking.Ranked }, string)
			if scope == 1 then
				local entries: { Ranking.Entry } = {}
				for _, player in Players:GetPlayers() do
					table.insert(entries, {
						userId = player.UserId,
						name = player.DisplayName,
						score = PlayerState.numberOf(player, current.attribute),
					})
				end
				return Ranking.sort(entries), ""
			end
			local key = `{current.id}{scope}`
			if os.clock() - (askedAt[key] or -math.huge) > ASK_AGAIN_SECONDS then
				askedAt[key] = os.clock()
				NetworkController.send("RequestBoard", current.id, scope == 3)
			end
			local answer = answers[key]
			if not answer then
				return {}, "Loading"
			elseif not answer.entries then
				return {}, "This ranking could not be loaded. Try again in a minute."
			elseif #answer.entries == 0 then
				return {}, "Nobody is on this board yet. Scores appear within a few minutes."
			end
			return answer.entries, "Updated every few minutes."
		end

		update = function()
			local current = LeaderboardConfig[board]
			choice.setText(current.displayName, SCOPES[scope])
			choice.setButton("Before", "Back", true)
			choice.setButton("Next", "Next", true)
			choice.setButton("Scope", SCOPES[scope % #SCOPES + 1], true)
			shown, note.Text = read(current)
			note.Visible = note.Text ~= ""
			for index = 1, math.min(#shown, MOST_ROWS) do
				local entry = shown[index]
				local row = rows[index]
				if not row then
					row = addRow(index)
					rows[index] = row
				end
				local score = PlayerState.commas(entry.score)
				row.setText(
					`{entry.rank}. {entry.name}{if entry.userId == localPlayer.UserId
						then " (you)"
						else ""}`,
					if current.unit == "$" then `${score}` else `{score} {current.unit}`
				)
				row.setSwatch(MEDALS[entry.rank] or color.line)
				row.setButton(
					"Profile",
					if Players:GetPlayerByUserId(entry.userId) then "Profile" else nil,
					true
				)
				row.setVisible(true)
			end
			for index = #shown + 1, #rows do
				rows[index].setVisible(false)
			end
		end
		NetworkController.listen(
			"Board",
			function(boardId: string, friendsOnly: boolean, entries: { Ranking.Ranked }?)
				local key = `{boardId}{if friendsOnly then 3 else 2}`
				answers[key] = { entries = entries, at = os.clock() }
				update()
			end
		)
		return update
	end
end
