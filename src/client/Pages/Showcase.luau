--!strict
-- The bunkers on this server that anyone may walk into, best loved first. The first three also stand in
-- the hub as small models.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BunkerTierCatalog = require(Shared.Config.BunkerTierCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local NetworkController = require(script.Parent.Parent.Controllers.NetworkController)
local PlayerState = require(script.Parent.Parent.PlayerState)
local Plots = require(script.Parent.Parent.Plots)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

type Entry = { player: Player, plotId: number, stars: number, onStage: boolean }

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

-- `openPlayer` shows what can be done with a player.
return function(openPlayer: (player: Player) -> ()): (tab: MenuPanel.Tab) -> () -> ()
	return function(tab: MenuPanel.Tab): () -> ()
		tab.note(
			"Give stars to bunkers you like, after a look around. The three with the most stand in the hub. "
				.. "You choose under Players whether yours takes part."
		)
		local listed: { Entry } = {}
		local rows: { MenuPanel.Row } = {}
		for index = 1, Players.MaxPlayers do
			rows[index] = tab.row(`Bunker{index}`, color.line, {
				{
					name = "Stars",
					colorHex = color.accent,
					press = function()
						if listed[index] then
							openPlayer(listed[index].player)
						end
					end,
				},
				{
					name = "Visit",
					colorHex = color.positive,
					press = function()
						if listed[index] then
							NetworkController.send("VisitBunker", listed[index].plotId)
						end
					end,
				},
			})
		end
		local none = tab.note("No bunker is open to everyone right now.")

		return function()
			local stage: { [number]: boolean } = {}
			local showcase = ReplicatedStorage:FindFirstChild("Showcase")
			for _, plotId in if showcase then showcase:GetAttributes() else {} do
				stage[plotId :: number] = true
			end
			table.clear(listed)
			for _, player in Players:GetPlayers() do
				local state = Plots.of(player.UserId)
				if state and state:GetAttribute("Visits") == "Everyone" then
					local plotId = tonumber(state.Name) :: number
					table.insert(listed, {
						player = player,
						plotId = plotId,
						stars = PlayerState.numberOf(player, "Stat_stars"),
						onStage = stage[plotId] == true,
					})
				end
			end
			table.sort(listed, function(a: Entry, b: Entry): boolean
				return if a.stars ~= b.stars then a.stars > b.stars else a.plotId < b.plotId
			end)
			for index, row in rows do
				local entry = listed[index]
				row.setVisible(entry ~= nil)
				if entry then
					local player = entry.player
					local isMine = player == localPlayer
					local tier =
						BunkerTierCatalog[math.max(1, PlayerState.numberOf(player, "BunkerTier"))]
					row.setSwatch(if entry.onStage then color.heading else color.line)
					row.setText(
						`{player.DisplayName}{if isMine then " (you)" else ""}, ★ {entry.stars}`,
						`{tier.displayName}, {PlayerState.plural(
							PlayerState.numberOf(player, "Stat_mostStructures"),
							"structure"
						)} at most.{if entry.onStage then " Shown in the hub." else ""}`
					)
					row.setButton("Stars", if isMine then nil else "Give stars", true)
					row.setButton("Visit", if isMine then nil else "Visit", true)
				end
			end
			none.Visible = #listed == 0
		end
	end
end
