--!strict
-- The main menu: play, choose a bunker, or look something up first. TitleController decides what it says.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiTheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UiTheme)
local Icons = require(script.Parent.Icons)
local Screen = require(script.Parent.Screen)
local Widgets = require(script.Parent.Widgets)

export type Slot = { title: string, detail: string, canPlay: boolean }
export type Handlers = {
	play: (slot: number?) -> (), -- Nil for the bunker that is already open.
	encyclopedia: () -> (),
	settings: () -> (),
}
export type TitlePanel = {
	setVisible: (visible: boolean) -> (),
	setSlots: (slots: { Slot }) -> (),
	-- Whether the bunker is there to be played, and what to say while it is not.
	setReady: (ready: boolean, text: string) -> (),
	setAlert: (text: string?, colorHex: string) -> (),
	firstButton: () -> GuiObject,
}

type Card = {
	button: TextButton,
	title: TextLabel,
	detail: TextLabel,
	open: GuiObject,
	locked: GuiObject,
}

local COLUMN = 300
local GAP = 28

local color = UiTheme.color

local TitlePanel = {}

function TitlePanel.new(parent: Instance, handlers: Handlers): TitlePanel
	-- Under the menu, which opens on top of it.
	local gui, root = Widgets.screen(parent, "Title", 3)
	gui.Enabled = false

	-- Over the whole screen, also outside the safe area, and it keeps clicks from the world.
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.Active = true
	shade.BackgroundColor3 = Color3.fromHex(color.sunken)
	shade.BackgroundTransparency = 0.45
	shade.BorderSizePixel = 0
	shade.AnchorPoint = Vector2.new(0.5, 0.5)
	shade.Position = UDim2.fromScale(0.5, 0.5)
	shade.Size = UDim2.fromScale(1.6, 1.6)
	shade.ZIndex = 0
	shade.Parent = gui

	local page = Widgets.scroll(root, "Page", "Y")
	page.Size = UDim2.fromScale(1, 1)
	page.ScrollBarThickness = 0
	Widgets.padding(page, 12, 10)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, GAP)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = page

	local function column(name: string, order: number): Frame
		local frame = Widgets.group(page, name)
		frame.LayoutOrder = order
		frame.Size = UDim2.fromOffset(COLUMN, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		Widgets.column(frame, 8)
		return frame
	end

	local left = column("Main", 1)
	local name = Widgets.line(left, 1, UiTheme.text.display, "Heavy", color.heading)
	name.Name = "GameName"
	name.Text = "BUILD A BUNKER"
	name.LineHeight = 0.95
	local line = Widgets.line(left, 2, UiTheme.text.body)
	line.Text = "Dig down, build a home, and be ready when the siren sounds."
	local play = Widgets.button(left, "Play", color.accent)
	play.Name = "Play"
	play.LayoutOrder = 3
	play.TextSize = UiTheme.text.title
	play.Size = UDim2.new(1, 0, 0, 56)
	play.Activated:Connect(function()
		if play:GetAttribute("Enabled") then
			handlers.play()
		end
	end)
	local pair = Widgets.group(left, "Pair")
	pair.LayoutOrder = 4
	pair.Size = UDim2.new(1, 0, 0, UiTheme.tapSize)
	Widgets.row(pair, 8)
	local function small(label: string, press: () -> ())
		local button = Widgets.button(pair, label, color.quiet)
		button.Name = label
		button.Size = UDim2.new(0.5, -4, 1, 0)
		button.Activated:Connect(function()
			press()
		end)
	end
	small("Encyclopedia", handlers.encyclopedia)
	small("Settings", handlers.settings)
	local alert = Widgets.tag(left, color.accent)
	alert.Name = "Alert"
	alert.LayoutOrder = 5
	alert.TextSize = UiTheme.text.small
	alert.Size = UDim2.fromOffset(0, 28)
	alert.Visible = false

	local right = column("Bunkers", 2)
	local heading = Widgets.line(right, 1, UiTheme.text.heading, "Bold")
	heading.Text = "Your bunkers"
	local cards: { Card } = {}
	local function addCard(index: number): Card
		local button = Widgets.button(right, "", color.raised)
		button.Name = `Bunker{index}`
		button.LayoutOrder = 1 + index
		button.Size = UDim2.new(1, 0, 0, 84)
		local function icon(shape: string): GuiObject
			local made = Icons.new(button, shape, 36, color.heading)
			made.AnchorPoint = Vector2.new(0, 0.5)
			made.Position = UDim2.new(0, 14, 0.5, 0)
			return made
		end
		local openIcon, lockedIcon = icon("Bunker"), icon("Locked")
		local words = Widgets.group(button, "Words")
		words.Position = UDim2.fromOffset(64, 0)
		words.Size = UDim2.new(1, -74, 1, 0)
		Widgets.column(words, 3).VerticalAlignment = Enum.VerticalAlignment.Center
		local title = Widgets.line(words, 1, UiTheme.text.label, "Bold")
		title.Name = "Title"
		local detail = Widgets.line(words, 2, UiTheme.text.small, nil, color.muted)
		detail.Name = "Detail"
		button.Activated:Connect(function()
			if button:GetAttribute("Enabled") and play:GetAttribute("Enabled") then
				handlers.play(index)
			end
		end)
		return {
			button = button,
			title = title,
			detail = detail,
			open = openIcon,
			locked = lockedIcon,
		}
	end

	local function arrange()
		local compact = Screen.isCompact()
		layout.FillDirection = if compact
			then Enum.FillDirection.Vertical
			else Enum.FillDirection.Horizontal
		-- Short screens need the room for the buttons.
		name.TextSize = if Screen.size().Y < 420 then 32 else UiTheme.text.display
	end
	Screen.Changed:Connect(arrange)
	arrange()

	return {
		setVisible = function(visible: boolean)
			gui.Enabled = visible
		end,
		setSlots = function(slots: { Slot })
			for index, slot in slots do
				local card = cards[index] or addCard(index)
				cards[index] = card
				card.title.Text = slot.title
				card.detail.Text = slot.detail
				card.button:SetAttribute("Enabled", slot.canPlay)
				card.open.Visible = index == 1 or slot.canPlay
				card.locked.Visible = not card.open.Visible
				card.button.AutoButtonColor = slot.canPlay
				card.button.Selectable = slot.canPlay
				card.button.BackgroundTransparency = if slot.canPlay then 0.05 else 0.45
			end
		end,
		setReady = function(ready: boolean, text: string)
			play.Text = text
			Widgets.setEnabled(play, ready, color.accent)
		end,
		setAlert = function(text: string?, colorHex: string)
			alert.Visible = text ~= nil
			alert.Text = text or ""
			alert.BackgroundColor3 = Color3.fromHex(colorHex)
		end,
		firstButton = function(): GuiObject
			return play
		end,
	}
end

return TitlePanel
