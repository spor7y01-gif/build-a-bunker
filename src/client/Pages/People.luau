--!strict
-- The players on this server and what can be done together: visit, rate, trade, build and invite. Below
-- are the rules for one's own bunker. The server checks every request again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BunkerTierCatalog = require(Shared.Config.BunkerTierCatalog)
local SocialConfig = require(Shared.Config.SocialConfig)
local TradeConfig = require(Shared.Config.TradeConfig)
local UiTheme = require(Shared.Config.UiTheme)
local Progression = require(Shared.Util.Progression)
local NetworkController = require(script.Parent.Parent.Controllers.NetworkController)
local PlayerState = require(script.Parent.Parent.PlayerState)
local Plots = require(script.Parent.Parent.Plots)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local MOST_BLUEPRINTS = 3
local color = UiTheme.color
local localPlayer = Players.LocalPlayer

type Toggle = { name: string, title: string, on: string, off: string }

local TOGGLES: { Toggle } = {
	{
		name = "friendsBuild",
		title = "Friends may build",
		on = "Your Roblox friends can dig and build here.",
		off = "Only players you pick yourself can dig and build here.",
	},
	{
		name = "helpersDig",
		title = "Helpers may dig",
		on = "Players who may build can also dig.",
		off = "Players who may build cannot dig.",
	},
	{
		name = "helpersRemove",
		title = "Helpers may change your things",
		on = "Helpers can move and take away what you built.",
		off = "Helpers can only move and take away what they placed themselves.",
	},
	{
		name = "showcase",
		title = "Take part in the showcase",
		on = "Your bunker can stand in the hub, while everyone may visit it.",
		off = "Your bunker never appears in the showcase.",
	},
}

local People = {}

local chosen: Player? = nil

-- Opens the page with this player on top.
function People.choose(player: Player?)
	chosen = player
end

function People.build(tab: MenuPanel.Tab): () -> ()
	local update: () -> ()
	local canInvite = false
	task.spawn(function()
		local ok, can = pcall(function(): boolean
			return SocialService:CanSendGameInviteAsync(localPlayer)
		end)
		canInvite = ok and can
	end)
	local function press(name: string, colorHex: string, run: (player: Player) -> ()): any
		return {
			name = name,
			colorHex = colorHex,
			press = function()
				if chosen then
					run(chosen)
				end
				update()
			end,
		}
	end

	local head = tab.row("Chosen", nil, {
		{
			name = "Everyone",
			colorHex = color.neutral,
			press = function()
				chosen = nil
				update()
			end,
		},
	})
	local visit = tab.row("Visit", nil, {
		press("Go", color.positive, function(player: Player)
			local state = Plots.of(player.UserId)
			if state then
				NetworkController.send("VisitBunker", tonumber(state.Name))
			end
		end),
	})
	local stars: { any } = {}
	for _, rating in SocialConfig.ratings do
		table.insert(
			stars,
			press(`Star{rating.stars}`, color.accent, function(player: Player)
				NetworkController.send("RateBunker", player.UserId, rating.stars)
			end)
		)
	end
	local rate = tab.row("Rate", nil, stars)
	local trade = tab.row("Trade", nil, {
		press("Ask", color.accent, function(player: Player)
			NetworkController.send("RequestTrade", player.UserId)
		end),
	})
	local build = tab.row("Build", nil, {
		press("Allow", color.neutral, function(player: Player)
			local state = Plots.of(localPlayer.UserId)
			local on = state ~= nil and state:GetAttribute(`Named_{player.UserId}`) == true
			NetworkController.send("SetBuilder", player.UserId, not on)
		end),
	})
	local shares: { any } = {}
	for index = 1, MOST_BLUEPRINTS do
		table.insert(
			shares,
			press(`Share{index}`, color.neutral, function(player: Player)
				NetworkController.send("ShareBlueprint", index, player.UserId)
			end)
		)
	end
	local share = tab.row("Blueprint", nil, shares)
	local block = tab.row("Block", nil, {
		press("Block", color.neutral, function(player: Player)
			local state = Plots.of(localPlayer.UserId)
			local on = state ~= nil and state:GetAttribute(`Blocked_{player.UserId}`) == true
			NetworkController.send("SetBlocked", player.UserId, not on)
		end),
	})

	local listHeading = tab.heading("On this server")
	local rows: { MenuPanel.Row } = {}
	local listed: { Player } = {}
	for index = 1, Players.MaxPlayers do
		rows[index] = tab.row(`Player{index}`, nil, {
			{
				name = "Choose",
				colorHex = color.neutral,
				press = function()
					chosen = listed[index]
					update()
				end,
			},
		})
		rows[index].setVisible(false)
	end
	local invite = tab.row("Invite", nil, {
		{
			name = "Invite",
			colorHex = color.accent,
			press = function()
				pcall(function()
					SocialService:PromptGameInvite(localPlayer)
				end)
			end,
		},
	})

	local rulesHeading = tab.heading("Your bunker's rules")
	local visits = tab.row("Visits", nil, {
		{
			name = "Change",
			colorHex = color.accent,
			press = function()
				local now = localPlayer:GetAttribute("Access_visits")
				for index, option in SocialConfig.visits do
					if option.id == now then
						local after = SocialConfig.visits[index % #SocialConfig.visits + 1]
						NetworkController.send("SetAccess", "visits", after.id)
					end
				end
			end,
		},
	})
	local toggles: { MenuPanel.Row } = {}
	for index, toggle in TOGGLES do
		toggles[index] = tab.row(toggle.name, nil, {
			{
				name = "Change",
				colorHex = color.neutral,
				press = function()
					local on = localPlayer:GetAttribute(`Access_{toggle.name}`) == true
					NetworkController.send("SetAccess", toggle.name, not on)
				end,
			},
		})
	end

	local function about(player: Player): string
		local level = Progression.levelFor(PlayerState.numberOf(player, "Xp"))
		local tier = BunkerTierCatalog[math.max(1, PlayerState.numberOf(player, "BunkerTier"))]
		local praise = PlayerState.numberOf(player, "Stat_stars")
		return `Level {level}, {tier.displayName}`
			.. (if praise > 0 then `, ★ {praise}` else "")
			.. (if Plots.isFriend(player) then ". Your friend" else "")
	end

	local function updateChosen(player: Player?)
		for _, row in { head, visit, rate, trade, build, share, block } do
			row.setVisible(player ~= nil)
		end
		if not player then
			return
		end
		head.setText(player.DisplayName, about(player))
		head.setButton("Everyone", "All players", true)

		local theirs, mine = Plots.of(player.UserId), Plots.of(localPlayer.UserId)
		local may = theirs ~= nil and Plots.mayVisit(theirs)
		visit.setText(
			"Visit",
			if not theirs
				then "They have no plot yet."
				elseif
					may
				then "Go to their gate. Look around, but only change things if they let you."
				else "Their bunker is private."
		)
		visit.setButton("Go", if theirs then "Go there" else nil, may)

		local toured = localPlayer:GetAttribute(`Toured_{player.UserId}`) == true
		local given = PlayerState.number(`Rated_{player.UserId}`)
		local enough = PlayerState.level() >= SocialConfig.rateMinLevel
		rate.setText(
			"Give their bunker stars",
			if not enough
				then `Reach level {SocialConfig.rateMinLevel} first.`
				elseif
					not toured
				then `Look around inside for {SocialConfig.rateAfterSeconds} seconds first.`
				elseif given > 0 then "You can change your mind."
				else "Praise only, there is no bad rating."
		)
		for _, rating in SocialConfig.ratings do
			rate.setButton(
				`Star{rating.stars}`,
				rating.label,
				toured and enough,
				if given == rating.stars then color.positive else color.accent
			)
		end

		local high = PlayerState.level() >= TradeConfig.minLevel
		local allowed = localPlayer:GetAttribute("CanTrade") == true
		trade.setText(
			"Trade materials",
			if not allowed
				then "Trading is not available for your account."
				elseif
					high
				then "Stand next to each other. Both of you must agree before anything changes hands."
				else `Trading opens at level {TradeConfig.minLevel}.`
		)
		trade.setButton("Ask", "Ask to trade", high and allowed)

		local named = mine ~= nil and mine:GetAttribute(`Named_{player.UserId}`) == true
		local helps = mine ~= nil and mine:GetAttribute(`Builder_{player.UserId}`) == true
		build.setText(
			"Building in your bunker",
			if named
				then "They can build with you until one of you leaves."
				elseif helps then "They can build here because friends may."
				else "They can look but not change anything."
		)
		build.setButton(
			"Allow",
			if mine then (if named then "Stop" else "Let them build") else nil,
			true,
			if named then color.neutral else color.positive
		)

		local any = false
		for index = 1, MOST_BLUEPRINTS do
			local has = PlayerState.number(`Blueprint_{index}`) > 0
			any = any or has
			share.setButton(`Share{index}`, if has then `Number {index}` else nil, true)
		end
		share.setVisible(any)
		share.setText(
			"Share a blueprint",
			"They need a free place for it, and pay for the pieces when they build it."
		)

		local gone = mine ~= nil and mine:GetAttribute(`Blocked_{player.UserId}`) == true
		block.setText(
			if gone then "Sent away from your bunker" else "Keep them out",
			if gone
				then "They cannot come in or ask you for anything."
				else "They leave your bunker, and cannot come in or ask you for anything this visit."
		)
		block.setButton("Block", if gone then "Let back in" else "Send away", mine ~= nil)
	end

	update = function()
		if chosen and not chosen.Parent then
			chosen = nil
		end
		updateChosen(chosen)

		table.clear(listed)
		for _, player in Players:GetPlayers() do
			if player ~= localPlayer then
				table.insert(listed, player)
			end
		end
		table.sort(listed, function(a: Player, b: Player): boolean
			return string.lower(a.DisplayName) < string.lower(b.DisplayName)
		end)
		listHeading.Visible = chosen == nil
		rulesHeading.Visible = chosen == nil
		for index, row in rows do
			local player = listed[index]
			row.setVisible(chosen == nil and player ~= nil)
			if player then
				row.setText(player.DisplayName, about(player))
				row.setButton("Choose", "Choose", true)
			end
		end
		invite.setVisible(chosen == nil and (canInvite or #listed == 0))
		invite.setText(
			if #listed == 0 then "Nobody else is here yet" else "Invite friends",
			"Friends can shelter together, help each other up and build side by side."
		)
		invite.setButton("Invite", if canInvite then "Invite" else nil, true)

		visits.setVisible(chosen == nil)
		for _, option in SocialConfig.visits do
			if option.id == localPlayer:GetAttribute("Access_visits") then
				visits.setText(`Who may visit: {option.label}`, option.description)
			end
		end
		visits.setButton("Change", "Change", true)
		for index, toggle in TOGGLES do
			local on = localPlayer:GetAttribute(`Access_{toggle.name}`) == true
			toggles[index].setVisible(chosen == nil)
			toggles[index].setText(
				`{toggle.title}: {if on then "yes" else "no"}`,
				if on then toggle.on else toggle.off
			)
			toggles[index].setButton(
				"Change",
				if on then "On" else "Off",
				true,
				if on then color.positive else color.neutral
			)
		end
	end
	return update
end

return People
