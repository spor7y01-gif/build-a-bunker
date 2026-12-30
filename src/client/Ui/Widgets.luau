--!strict
-- The few interface pieces that every screen is made of. Phase 6 replaces these with the full design
-- system.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.WorldConfig)

local palette = WorldConfig.palette

local Widgets = {}

function Widgets.rounded(object: GuiObject, radius: number)
	local corner = object:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = object
end

function Widgets.padding(object: GuiObject, x: number, y: number)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, y)
	padding.PaddingBottom = UDim.new(0, y)
	padding.PaddingLeft = UDim.new(0, x)
	padding.PaddingRight = UDim.new(0, x)
	padding.Parent = object
end

function Widgets.text(parent: Instance, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.GothamMedium)
	label.TextColor3 = Color3.fromHex(palette.cream)
	label.TextSize = size
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

function Widgets.button(parent: Instance, label: string, colorHex: string): TextButton
	local object = Instance.new("TextButton")
	object.BackgroundColor3 = Color3.fromHex(colorHex)
	object.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	object.TextColor3 = Color3.fromHex(palette.bedrock)
	object.TextSize = 16
	object.Text = label
	Widgets.rounded(object, 10)
	object.Parent = parent
	return object
end

function Widgets.panel(parent: Instance, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = Color3.fromHex(palette.bedrock)
	frame.BackgroundTransparency = 0.12
	frame.BorderSizePixel = 0
	-- Clicks on a panel must not reach the world behind it.
	frame.Active = true
	Widgets.rounded(frame, 12)
	frame.Parent = parent
	return frame
end

function Widgets.row(parent: Instance, gap: number): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	layout.Parent = parent
	return layout
end

function Widgets.screen(parent: Instance, name: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent
	return gui
end

return Widgets
