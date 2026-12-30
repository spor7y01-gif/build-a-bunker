--!strict
-- The design system's components. Every screen is made of these, and they take their looks from UiTheme.
-- Sizes are in units, see Screen.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiTheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UiTheme)
local Preferences = require(script.Parent.Parent.Preferences)
local Icons = require(script.Parent.Icons)
local Screen = require(script.Parent.Screen)

export type Weight = "Regular" | "Bold" | "Heavy"

local color = UiTheme.color
local FONTS: { [string]: Font } = {
	Regular = Font.fromEnum(Enum.Font.GothamMedium),
	Bold = Font.fromEnum(Enum.Font.GothamBold),
	Heavy = Font.fromEnum(Enum.Font.GothamBlack),
}
-- How far a window travels as it appears.
local RISE = 14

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

function Widgets.maxSize(object: GuiObject, width: number, height: number?): UISizeConstraint
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(width, height or math.huge)
	limit.Parent = object
	return limit
end

function Widgets.text(parent: Instance, size: number, weight: Weight?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = FONTS[weight or "Regular"]
	label.TextColor3 = Color3.fromHex(color.text)
	label.TextSize = size
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

-- Text that takes the full width and as much height as it needs, for use in a column.
function Widgets.line(
	parent: Instance,
	order: number,
	size: number,
	weight: Weight?,
	colorHex: string?
): TextLabel
	local label = Widgets.text(parent, size, weight)
	label.LayoutOrder = order
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.TextColor3 = Color3.fromHex(colorHex or color.text)
	return label
end

function Widgets.button(parent: Instance, label: string, colorHex: string): TextButton
	local object = Instance.new("TextButton")
	object.BackgroundColor3 = Color3.fromHex(colorHex)
	object.BorderSizePixel = 0
	object.FontFace = FONTS.Bold
	object.TextColor3 = Color3.fromHex(color.onBright)
	object.TextSize = UiTheme.text.body
	object.Text = label
	Widgets.rounded(object, UiTheme.corner.medium)
	object.Parent = parent
	return object
end

-- A button that grows with its text.
function Widgets.fittedButton(parent: Instance, label: string, colorHex: string): TextButton
	local object = Widgets.button(parent, label, colorHex)
	object.Size = UDim2.fromOffset(0, UiTheme.tapSize)
	object.AutomaticSize = Enum.AutomaticSize.X
	Widgets.padding(object, 12, 0)
	return object
end

-- A square button with an icon. Give it a tooltip, because an icon alone is a riddle.
function Widgets.iconButton(parent: Instance, icon: string, colorHex: string): TextButton
	local object = Widgets.button(parent, "", colorHex)
	object.Size = UDim2.fromOffset(UiTheme.tapSize, UiTheme.tapSize)
	local picture = Icons.new(object, icon, 22, color.onBright)
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	return object
end

-- A disabled button stays readable. Pressing it is up to whoever listens, which reads the attribute.
function Widgets.setEnabled(button: TextButton, enabled: boolean, colorHex: string)
	button:SetAttribute("Enabled", enabled)
	button.AutoButtonColor = enabled
	button.BackgroundColor3 = Color3.fromHex(if enabled then colorHex else color.sunken)
	button.TextColor3 = Color3.fromHex(if enabled then color.onBright else color.muted)
end

function Widgets.panel(parent: Instance, name: string, transparency: number?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = Color3.fromHex(color.surface)
	frame.BorderSizePixel = 0
	-- Clicks on a panel must not reach the world behind it.
	frame.Active = true
	Widgets.rounded(frame, UiTheme.corner.large)
	Widgets.seeThrough(frame, transparency or UiTheme.panelTransparency)
	frame.Parent = parent
	return frame
end

-- Lets some of the world through, unless the player asked for solid panels.
function Widgets.seeThrough(object: GuiObject, transparency: number)
	local edge = Instance.new("UIStroke")
	edge.Name = "SolidEdge"
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = Color3.fromHex(color.muted)
	edge.Thickness = 1.5
	edge.Parent = object
	Preferences.follow("SolidPanels", function()
		local solid = Preferences.isOn("SolidPanels")
		object.BackgroundTransparency = if solid
			then 0
			else transparency * GuiService.PreferredTransparency
		edge.Enabled = solid
	end)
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

function Widgets.column(parent: Instance, gap: number): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	layout.Parent = parent
	return layout
end

-- An invisible frame, for grouping.
function Widgets.group(parent: Instance, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	return frame
end

function Widgets.scroll(parent: Instance, name: string, direction: "X" | "Y"): ScrollingFrame
	local frame = Instance.new("ScrollingFrame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ScrollBarThickness = if direction == "Y" then 6 else 3
	frame.ScrollBarImageColor3 = Color3.fromHex(color.muted)
	frame.CanvasSize = UDim2.new()
	frame.AutomaticCanvasSize = (Enum.AutomaticSize :: any)[direction]
	frame.ScrollingDirection = (Enum.ScrollingDirection :: any)[direction]
	-- Lets a gamepad scroll to what is outside the visible part.
	frame.SelectionGroup = true
	frame.Selectable = false
	frame.Parent = parent
	return frame
end

export type Bar = { track: Frame, set: (share: number, colorHex: string) -> () }

function Widgets.bar(parent: Instance, height: number): Bar
	local track = Instance.new("Frame")
	track.Name = "Progress"
	track.Size = UDim2.new(1, 0, 0, height)
	track.BackgroundColor3 = Color3.fromHex(color.sunken)
	track.BorderSizePixel = 0
	Widgets.rounded(track, height / 2)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	Widgets.rounded(fill, height / 2)
	fill.Parent = track
	track.Parent = parent
	return {
		track = track,
		set = function(share: number, colorHex: string)
			fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
			fill.BackgroundColor3 = Color3.fromHex(colorHex)
		end,
	}
end

-- A small label with a colored background, such as a rarity.
function Widgets.tag(parent: Instance, colorHex: string): TextLabel
	local label = Widgets.text(parent, UiTheme.smallestText, "Bold")
	label.TextWrapped = false
	label.TextColor3 = Color3.fromHex(color.onBright)
	label.BackgroundTransparency = 0
	label.BackgroundColor3 = Color3.fromHex(colorHex)
	label.Size = UDim2.fromOffset(0, 20)
	label.AutomaticSize = Enum.AutomaticSize.X
	Widgets.rounded(label, UiTheme.corner.small)
	Widgets.padding(label, 7, 0)
	return label
end

function Widgets.search(parent: Instance, hint: string, onTyped: (text: string) -> ()): TextBox
	local box = Instance.new("TextBox")
	box.Name = "Search"
	box.BackgroundColor3 = Color3.fromHex(color.sunken)
	box.BorderSizePixel = 0
	box.ClearTextOnFocus = false
	box.FontFace = FONTS.Regular
	box.PlaceholderText = hint
	box.PlaceholderColor3 = Color3.fromHex(color.muted)
	box.Text = ""
	box.TextColor3 = Color3.fromHex(color.text)
	box.TextSize = UiTheme.text.body
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextTruncate = Enum.TextTruncate.AtEnd
	box.Size = UDim2.new(1, 0, 0, UiTheme.tapSize)
	Widgets.rounded(box, UiTheme.corner.medium)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 38)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = box
	local icon = Icons.new(box, "Search", 20, color.muted)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, -28, 0.5, 0)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		onTyped(box.Text)
	end)
	box.Parent = parent
	return box
end

-- Moves a window up into place as it appears. Nothing waits for it.
function Widgets.appear(object: GuiObject, resting: UDim2)
	if not Preferences.allowsMotion() then
		object.Position = resting
		return
	end
	object.Position = resting + UDim2.fromOffset(0, RISE)
	TweenService:Create(
		object,
		TweenInfo.new(UiTheme.seconds.normal, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = resting }
	):Play()
end

-- The frame around whatever a gamepad has selected.
function Widgets.selectionFrame(): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Selection"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(1, 6, 1, 6)
	frame.Position = UDim2.fromOffset(-3, -3)
	Widgets.rounded(frame, UiTheme.corner.medium + 2)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex(color.text)
	stroke.Thickness = 4
	stroke.Parent = frame
	return frame
end

Widgets.screen = Screen.new

return Widgets
