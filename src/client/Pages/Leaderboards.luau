--!strict
-- Ranks the players on this server, from the stats the server publishes on each of them.
--
-- Phase 8 adds rankings over all servers. They need a place for scores that lasts, and can fill the same
-- rows from a list of Ranking entries.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LeaderboardConfig = require(Shared.Config.LeaderboardConfig)
local UiTheme = require(Shared.Config.UiTheme)
local Ranking = require(Shared.Util.Ranking)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local MEDALS = { "#FFD36B", "#D3DAE2", "#E0A070" }

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

-- `openProfile` shows the profile of a player who is here.
return function(openProfile: (player: Player) -> ()): (tab: MenuPanel.Tab) -> () -> ()
	return function(tab: MenuPanel.Tab): () -> ()
		local board = 1
		local update: () -> ()
		local choice = tab.row("Board", nil, {
			{
				name = "Before",
				colorHex = color.neutral,
				press = function()
					board = (board - 2) % #LeaderboardConfig + 1
					update()
				end,
			},
			{
				name = "Next",
				colorHex = color.neutral,
				press = function()
					board = board % #LeaderboardConfig + 1
					update()
				end,
			},
		})
		local rows: { MenuPanel.Row } = {}
		local shown: { Ranking.Ranked } = {}
		local note = tab.note("Rankings over all servers are not open yet.")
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

		update = function()
			local current = LeaderboardConfig[board]
			choice.setText(current.displayName, "Players on this server")
			choice.setButton("Before", "Back", true)
			choice.setButton("Next", "Next", true)
			local entries: { Ranking.Entry } = {}
			for _, player in Players:GetPlayers() do
				table.insert(entries, {
					userId = player.UserId,
					name = player.DisplayName,
					score = PlayerState.numberOf(player, current.attribute),
				})
			end
			shown = Ranking.sort(entries)
			for index, entry in shown do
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
				row.setButton("Profile", "Profile", true)
				row.setVisible(true)
			end
			for index = #shown + 1, #rows do
				rows[index].setVisible(false)
			end
		end
		return update
	end
end
