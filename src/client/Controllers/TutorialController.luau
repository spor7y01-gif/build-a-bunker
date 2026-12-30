--!strict
-- A small card with the next thing to do, and a marker where to do it. The server counts the steps and gives
-- the rewards. A player can hide the card and still earn them, or skip the whole tutorial.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local UiTheme = require(Shared.Config.UiTheme)
local WorldConfig = require(Shared.Config.WorldConfig)
local PlotSpace = require(Shared.Util.PlotSpace)
local Progression = require(Shared.Util.Progression)
local BunkerReadings = require(script.Parent.Parent.BunkerReadings)
local Preferences = require(script.Parent.Parent.Preferences)
local Layers = require(script.Parent.Parent.Ui.Layers)
local Widgets = require(script.Parent.Parent.Ui.Widgets)
local DeviceController = require(script.Parent.DeviceController)
local HudController = require(script.Parent.HudController)
local NetworkController = require(script.Parent.NetworkController)

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

local TutorialController = { Name = "TutorialController" }

-- Nearer than this the player has found it.
local MARKER_MIN_STUDS = 12
local MARKER_SECONDS = 0.3
local MARKER_UP = Vector3.new(0, 1.5, 0)

-- The cells of a new bunker that each place stands for.
local CELLS: { [string]: WorldConfig.Cell } = {
	DigSite = { x = 7, y = 1, z = 10 },
	SellBox = WorldConfig.sellBoxCell,
	Entrance = { x = 7, y = 1, z = 6 },
}

local function whereIs(place: string?): Vector3?
	if place == "ToolShop" then
		for _, station in WorldConfig.stations do
			if station.id == place then
				return Vector3.new(station.x, 6, station.z)
			end
		end
	end
	local plotId = BunkerReadings.ownPlot()
	if not plotId or not place then
		return nil
	end
	local cell = CELLS[place]
	return if cell
		then PlotSpace.cellFrame(plotId, cell.x, cell.y, cell.z).Position
		else (PlotSpace.origin(plotId) * CFrame.new(0, 5, 0)).Position
end

function TutorialController.Start()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui, root = Widgets.screen(playerGui, "Tutorial")
	local card = Widgets.panel(root, "Card")
	card.AnchorPoint = Vector2.new(0, 0.5)
	card.Position = UDim2.new(0, 12, 0.45, 0)
	card.Size = UDim2.fromOffset(220, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.padding(card, 12, 10)
	Widgets.column(card, 4)
	local title = Widgets.line(card, 1, UiTheme.text.label, "Bold", color.heading)
	local detail = Widgets.line(card, 2, UiTheme.text.small)
	local reward = Widgets.line(card, 3, UiTheme.text.small, nil, color.good)
	local bar = Widgets.bar(card, 6)
	bar.track.LayoutOrder = 4
	local buttons = Widgets.group(card, "Buttons")
	buttons.LayoutOrder = 5
	buttons.Size = UDim2.new(1, 0, 0, UiTheme.tapSize)
	Widgets.row(buttons, 6)
	local hide = Widgets.button(buttons, "Hide", color.neutral)
	hide.Name = "Hide"
	hide.TextSize = UiTheme.text.small
	hide.Size = UDim2.new(0.5, -3, 1, 0)
	local skip = Widgets.button(buttons, "Skip all", color.neutral)
	skip.Name = "Skip"
	skip.LayoutOrder = 2
	skip.TextSize = UiTheme.text.small
	skip.Size = UDim2.new(0.5, -3, 1, 0)

	local anchor = Instance.new("Attachment")
	anchor.Name = "TutorialMarker"
	anchor.Parent = Workspace.Terrain
	local marker = Instance.new("BillboardGui")
	marker.Name = "Marker"
	marker.Adornee = anchor
	marker.AlwaysOnTop = true
	marker.ResetOnSpawn = false
	marker.Size = UDim2.fromOffset(150, 34)
	marker.StudsOffsetWorldSpace = MARKER_UP
	marker.Enabled = false
	local markerText = Widgets.text(marker, UiTheme.text.small, "Bold")
	markerText.Size = UDim2.fromScale(1, 1)
	markerText.BackgroundTransparency = 0.1
	markerText.BackgroundColor3 = Color3.fromHex(color.accent)
	markerText.TextColor3 = Color3.fromHex(color.onBright)
	markerText.TextXAlignment = Enum.TextXAlignment.Center
	Widgets.rounded(markerText, UiTheme.corner.medium)
	marker.Parent = playerGui

	local function refresh()
		local index = localPlayer:GetAttribute("TutorialStep") :: number? or 0
		local step = ProgressionConfig.tutorial[index]
		local disaster = playerGui:FindFirstChild("Disaster") :: any
		local warned = disaster ~= nil and disaster.Root.Warning.Visible
		-- The build catalog, disaster warnings and the menu need this part of a small screen.
		local covered = Layers.isOpen("Menu")
			or Layers.isOpen("Title")
			or Layers.isOpen("Trade")
			or Layers.isOpen("Challenge")
			or (
				DeviceController.current() == "Touch"
				and (
					warned
					or Layers.isOpen("Build")
					or Layers.isOpen("Results")
					or Layers.isOpen("Request")
					or Layers.isOpen("Down")
				)
			)
		gui.Enabled = step ~= nil and Preferences.isOn("ShowTips") and not covered
		if step then
			local value = localPlayer:GetAttribute(`Stat_{step.stat}`) :: number? or 0
			title.Text = if step.goal > 1
				then `{step.displayName} ({math.min(value, step.goal)}/{step.goal})`
				else step.displayName
			detail.Text = step.description
			reward.Text = `Reward: {Progression.costText({
				cash = step.reward.cash,
				materials = step.reward.materials,
			})}`
			bar.track.Visible = step.goal > 1
			bar.set(value / step.goal, color.good)
		end
	end
	hide.Activated:Connect(function()
		Preferences.set("ShowTips", false)
		HudController.say("Hidden. Your goals are in the menu, under Quests.", "Good")
	end)
	skip.Activated:Connect(function()
		NetworkController.send("SkipTutorial")
		HudController.say("Skipped. You can take it up again in the menu, under Quests.", "Good")
	end)
	localPlayer.AttributeChanged:Connect(refresh)
	task.spawn(function()
		while true do
			task.wait(MARKER_SECONDS)
			local step = ProgressionConfig.tutorial[localPlayer:GetAttribute("TutorialStep") :: any]
			local at = if step and gui.Enabled then whereIs(step.place) else nil
			local character = localPlayer.Character
			marker.Enabled = false
			if step and at and character then
				anchor.WorldPosition = at
				marker.Enabled = (character:GetPivot().Position - at).Magnitude > MARKER_MIN_STUDS
				markerText.Text = step.displayName
			end
		end
	end)
	DeviceController.Changed:Connect(refresh)
	Layers.Changed:Connect(refresh)
	task.spawn(function()
		local disaster = playerGui:WaitForChild("Disaster") :: any
		disaster
			:WaitForChild("Root")
			:WaitForChild("Warning")
			:GetPropertyChangedSignal("Visible")
			:Connect(refresh)
	end)
	refresh()
end

return TutorialController
