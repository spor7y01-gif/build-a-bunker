--!strict
-- A small card with the next thing to do. The server counts the steps and gives the rewards. A player
-- can hide the card and still earns them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local UiTheme = require(Shared.Config.UiTheme)
local Progression = require(Shared.Util.Progression)
local Preferences = require(script.Parent.Parent.Preferences)
local Layers = require(script.Parent.Parent.Ui.Layers)
local Widgets = require(script.Parent.Parent.Ui.Widgets)
local DeviceController = require(script.Parent.DeviceController)
local HudController = require(script.Parent.HudController)

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

local TutorialController = { Name = "TutorialController" }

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
	local hide = Widgets.button(card, "Hide", color.neutral)
	hide.LayoutOrder = 5
	hide.TextSize = UiTheme.text.small
	hide.Size = UDim2.new(1, 0, 0, 32)

	local function refresh()
		local index = localPlayer:GetAttribute("TutorialStep") :: number? or 0
		local step = ProgressionConfig.tutorial[index]
		local disaster = playerGui:FindFirstChild("Disaster") :: any
		local warned = disaster ~= nil and disaster.Root.Warning.Visible
		-- The build catalog, disaster warnings and the menu need this part of a small screen.
		local covered = Layers.isOpen("Menu")
			or Layers.isOpen("Title")
			or (
				DeviceController.current() == "Touch"
				and (warned or Layers.isOpen("Build") or Layers.isOpen("Results"))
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
	localPlayer.AttributeChanged:Connect(refresh)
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
