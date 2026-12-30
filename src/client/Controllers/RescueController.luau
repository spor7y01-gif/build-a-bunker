--!strict
-- What a player sees who went down in a disaster, and what shows the others where to help. The server
-- decides who goes down and publishes DownUntil on the Player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SocialConfig = require(Shared.Config.SocialConfig)
local UiTheme = require(Shared.Config.UiTheme)
local HudController = require(script.Parent.HudController)
local Layers = require(script.Parent.Parent.Ui.Layers)
local Widgets = require(script.Parent.Parent.Ui.Widgets)

local REFRESH_SECONDS = 0.2
local MARKER_STUDS = 200

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

local RescueController = { Name = "RescueController" }

local function left(player: Player): number?
	local untilTime = player:GetAttribute("DownUntil")
	return if type(untilTime) == "number"
		then math.max(0, untilTime - Workspace:GetServerTimeNow())
		else nil
end

function RescueController.Start()
	local gui, root = Widgets.screen(localPlayer:WaitForChild("PlayerGui"), "Down", 3)
	gui.Enabled = false
	local card = Widgets.panel(root, "Card", UiTheme.windowTransparency)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.62)
	card.Size = UDim2.new(1, -24, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.maxSize(card, 360)
	Widgets.padding(card, 16, 14)
	Widgets.column(card, 6)
	Widgets.line(card, 1, UiTheme.text.title, "Bold", color.heading).Text = "You are down!"
	local detail = Widgets.line(card, 2, UiTheme.text.body)
	local bar = Widgets.bar(card, 8)
	bar.track.LayoutOrder = 3

	local markers: { [Player]: BillboardGui } = {}
	local function mark(player: Player, seconds: number?)
		local marker = markers[player]
		local character = player.Character
		local part = if character then character.PrimaryPart else nil
		if not seconds or not part then
			if marker then
				marker:Destroy()
				markers[player] = nil
			end
			return
		end
		if not marker then
			marker = Instance.new("BillboardGui")
			marker.Name = "HelpMarker"
			marker.AlwaysOnTop = true
			marker.ResetOnSpawn = false
			marker.MaxDistance = MARKER_STUDS
			marker.Size = UDim2.fromOffset(150, 34)
			marker.StudsOffset = Vector3.new(0, 4, 0)
			local label = Widgets.text(marker, UiTheme.text.body, "Bold")
			label.Name = "Text"
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 0.1
			label.BackgroundColor3 = Color3.fromHex(color.badFill)
			label.TextXAlignment = Enum.TextXAlignment.Center
			Widgets.rounded(label, UiTheme.corner.medium)
			marker.Parent = localPlayer:WaitForChild("PlayerGui")
			markers[player] = marker
			HudController.say(`{player.DisplayName} is down. Help them up!`, "Bad")
		end
		marker.Adornee = part
		local label = marker:FindFirstChild("Text") :: TextLabel
		label.Text = `Needs help: {math.ceil(seconds)}`
	end

	local function refresh()
		local mine = left(localPlayer)
		gui.Enabled = mine ~= nil
		Layers.set("Down", gui.Enabled)
		if mine then
			detail.Text = `Somebody can still help you up, for {math.ceil(mine)} more seconds.`
			bar.set(mine / SocialConfig.downSeconds, color.accent)
		end
		for _, player in Players:GetPlayers() do
			if player ~= localPlayer then
				mark(player, left(player))
			end
		end
		-- Nobody helps themselves up, so they should not see the button for it.
		local character = localPlayer.Character
		local prompt = if mine and character
			then character:FindFirstChild("RescuePrompt", true)
			else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = false
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		mark(player, nil)
	end)
	task.spawn(function()
		while true do
			refresh()
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return RescueController
