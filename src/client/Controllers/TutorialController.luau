--!strict
-- A small card with the next thing to do. The server counts the steps and gives the rewards. A player
-- can hide the card and still earns them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local WorldConfig = require(Shared.Config.WorldConfig)
local Progression = require(Shared.Util.Progression)
local DeviceController = require(script.Parent.DeviceController)
local Widgets = require(script.Parent.Parent.Ui.Widgets)

local palette = WorldConfig.palette
local localPlayer = Players.LocalPlayer

local TutorialController = { Name = "TutorialController" }

function TutorialController.Start()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Widgets.screen(playerGui, "Tutorial")
	local card = Widgets.panel(gui, "Card")
	card.AnchorPoint = Vector2.new(0, 0.5)
	card.Position = UDim2.new(0, 12, 0.45, 0)
	card.Size = UDim2.fromOffset(220, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.padding(card, 12, 10)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = card

	local function line(order: number, size: number, colorHex: string): TextLabel
		local label = Widgets.text(card, size)
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(1, 0)
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.TextColor3 = Color3.fromHex(colorHex)
		return label
	end
	local title = line(1, 17, palette.lamp)
	title.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	local detail = line(2, 14, palette.cream)
	local reward = line(3, 14, palette.leafLight)
	local hide = Widgets.button(card, "Hide tips", palette.concrete)
	hide.LayoutOrder = 4
	hide.TextSize = 13
	hide.Size = UDim2.new(1, 0, 0, 32)

	local hidden = false
	local function refresh()
		local index = localPlayer:GetAttribute("TutorialStep") :: number? or 0
		local step = ProgressionConfig.tutorial[index]
		local build = playerGui:FindFirstChild("Build") :: ScreenGui?
		local menu = playerGui:FindFirstChild("Menu") :: ScreenGui?
		local disaster = playerGui:FindFirstChild("Disaster") :: any
		local warned = disaster ~= nil and disaster.Warning.Visible
		-- The build catalog, disaster warnings and the menu need this part of a small screen.
		local covered = (menu and menu.Enabled)
			or (DeviceController.current() == "Touch" and (warned or (build and build.Enabled)))
		gui.Enabled = step ~= nil and not hidden and not covered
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
		end
	end
	hide.Activated:Connect(function()
		hidden = true
		refresh()
	end)
	localPlayer.AttributeChanged:Connect(refresh)
	DeviceController.Changed:Connect(refresh)
	for _, name in { "Build", "Menu" } do
		local other = playerGui:WaitForChild(name) :: ScreenGui
		other:GetPropertyChangedSignal("Enabled"):Connect(refresh)
	end
	task.spawn(function()
		local disaster = playerGui:WaitForChild("Disaster") :: any
		disaster:WaitForChild("Warning"):GetPropertyChangedSignal("Visible"):Connect(refresh)
	end)
	refresh()
end

return TutorialController
