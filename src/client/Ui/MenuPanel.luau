--!strict
-- The menu window: tabs, each with a scrolling list of rows. It holds no game rules. MenuController
-- fills the rows and keeps them up to date. Rows are made once and then changed in place, so a gamepad
-- selection or a finger on a button is never lost.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.WorldConfig)
local Widgets = require(script.Parent.Widgets)

export type ButtonSpec = { name: string, colorHex: string, press: () -> () }
export type Row = {
	setText: (title: string, detail: string) -> (),
	-- Nil hides the button. A disabled one stays readable, and pressing it does nothing.
	setButton: (name: string, label: string?, enabled: boolean) -> (),
	-- From 0 to 1, or nil for no bar.
	setProgress: (share: number?, colorHex: string?) -> (),
	-- The colored square in front, which appears when it is first set.
	setSwatch: (colorHex: string) -> (),
	setVisible: (visible: boolean) -> (),
}
export type Tab = {
	heading: (text: string) -> TextLabel,
	row: (name: string, swatchHex: string?, buttons: { ButtonSpec }) -> Row,
}
export type MenuPanel = {
	addTab: (name: string, label: string) -> Tab,
	open: (tabName: string) -> (),
	close: () -> (),
	-- The name of the open tab, or nil when the window is closed.
	current: () -> string?,
	-- Where a gamepad starts.
	firstButton: () -> GuiObject,
}

local MAX_SIZE = Vector2.new(600, 480)
local TAB_HEIGHT = 44
local BUTTON_HEIGHT = 44 -- Large enough to tap.

local palette = WorldConfig.palette

local MenuPanel = {}

function MenuPanel.new(parent: Instance, onChanged: () -> ()): MenuPanel
	local gui = Widgets.screen(parent, "Menu")
	gui.DisplayOrder = 5
	gui.Enabled = false

	local window = Widgets.panel(gui, "Window")
	window.BackgroundTransparency = 0.04
	-- Below the bar with cash and the backpack, which matter most while trading.
	window.AnchorPoint = Vector2.new(0.5, 0)
	window.Position = UDim2.new(0.5, 0, 0, 56)
	window.Size = UDim2.new(0.94, 0, 1, -64)
	Widgets.padding(window, 12, 12)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = MAX_SIZE
	limit.Parent = window

	local bar = Instance.new("Frame")
	bar.Name = "Tabs"
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.new(1, -52, 0, TAB_HEIGHT)
	Widgets.row(bar, 6)
	bar.Parent = window

	local closeButton = Widgets.button(window, "X", palette.hazard)
	closeButton.Name = "Close"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.fromScale(1, 0)
	closeButton.Size = UDim2.fromOffset(TAB_HEIGHT, TAB_HEIGHT)

	local pages: { [string]: ScrollingFrame } = {}
	local tabButtons: { [string]: TextButton } = {}
	local tabCount = 0
	local current: string? = nil

	local function open(tabName: string)
		current = tabName
		gui.Enabled = true
		for name, page in pages do
			page.Visible = name == tabName
			tabButtons[name].BackgroundColor3 =
				Color3.fromHex(if name == tabName then palette.hazard else palette.concrete)
		end
		onChanged()
	end

	local function close()
		current = nil
		gui.Enabled = false
		onChanged()
	end
	closeButton.Activated:Connect(close)

	local function addTab(name: string, label: string): Tab
		tabCount += 1
		local tabButton = Widgets.button(bar, label, palette.concrete)
		tabButton.Name = name
		tabButton.LayoutOrder = tabCount
		-- Five tabs share the width, so they fit the narrowest phone.
		tabButton.Size = UDim2.new(0.2, -5, 1, 0)
		tabButton.TextScaled = true
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = 14
		fit.MinTextSize = 9
		fit.Parent = tabButton
		tabButton.Activated:Connect(function()
			open(name)
		end)
		tabButtons[name] = tabButton

		local page = Instance.new("ScrollingFrame")
		page.Name = name
		page.Position = UDim2.fromOffset(0, TAB_HEIGHT + 8)
		page.Size = UDim2.new(1, 0, 1, -TAB_HEIGHT - 8)
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 6
		page.CanvasSize = UDim2.new()
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.ScrollingDirection = Enum.ScrollingDirection.Y
		page.Visible = false
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 6)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = page
		page.Parent = window
		pages[name] = page

		local count = 0
		local function nextOrder(): number
			count += 1
			return count
		end

		local function heading(text: string): TextLabel
			local title = Widgets.text(page, 17)
			title.Name = "Heading"
			title.FontFace = Font.fromEnum(Enum.Font.GothamBold)
			title.TextColor3 = Color3.fromHex(palette.lamp)
			title.LayoutOrder = nextOrder()
			title.Size = UDim2.new(1, -10, 0, 0)
			title.AutomaticSize = Enum.AutomaticSize.Y
			title.Text = text
			return title
		end

		local function row(rowName: string, swatchHex: string?, buttons: { ButtonSpec }): Row
			local frame = Instance.new("Frame")
			frame.Name = rowName
			frame.LayoutOrder = nextOrder()
			frame.BackgroundColor3 = Color3.fromHex(palette.darkMetal)
			frame.Size = UDim2.new(1, -10, 0, 0)
			frame.AutomaticSize = Enum.AutomaticSize.Y
			Widgets.rounded(frame, 10)
			Widgets.padding(frame, 10, 6)
			local minimum = Instance.new("UISizeConstraint")
			minimum.MinSize = Vector2.new(0, BUTTON_HEIGHT + 12)
			minimum.Parent = frame

			-- Buttons take the width they need, and the text gets the rest.
			local flow = Widgets.row(frame, 6)
			flow.HorizontalFlex = Enum.UIFlexAlignment.None

			local swatch = Instance.new("Frame")
			swatch.Name = "Swatch"
			swatch.LayoutOrder = 1
			swatch.Size = UDim2.fromOffset(18, 18)
			swatch.BackgroundColor3 = Color3.fromHex(swatchHex or palette.concrete)
			swatch.Visible = swatchHex ~= nil
			Widgets.rounded(swatch, 5)
			swatch.Parent = frame

			local words = Instance.new("Frame")
			words.Name = "Words"
			words.LayoutOrder = 2
			words.BackgroundTransparency = 1
			words.Size = UDim2.fromOffset(0, 0)
			words.AutomaticSize = Enum.AutomaticSize.Y
			local grow = Instance.new("UIFlexItem")
			grow.FlexMode = Enum.UIFlexMode.Fill
			grow.Parent = words
			local stack = Instance.new("UIListLayout")
			stack.SortOrder = Enum.SortOrder.LayoutOrder
			stack.Padding = UDim.new(0, 2)
			stack.Parent = words
			words.Parent = frame

			local function line(order: number, size: number): TextLabel
				local text = Widgets.text(words, size)
				text.LayoutOrder = order
				text.Size = UDim2.fromScale(1, 0)
				text.AutomaticSize = Enum.AutomaticSize.Y
				return text
			end
			local title = line(1, 16)
			title.Name = "Title"
			title.FontFace = Font.fromEnum(Enum.Font.GothamBold)
			local detail = line(2, 14)
			detail.Name = "Detail"

			local track = Instance.new("Frame")
			track.Name = "Progress"
			track.LayoutOrder = 3
			track.Size = UDim2.new(1, 0, 0, 8)
			track.BackgroundColor3 = Color3.fromHex(palette.bedrock)
			track.Visible = false
			Widgets.rounded(track, 4)
			local fill = Instance.new("Frame")
			fill.BackgroundColor3 = Color3.fromHex(palette.leafLight)
			Widgets.rounded(fill, 4)
			fill.Parent = track
			track.Parent = words

			local made: { [string]: TextButton } = {}
			local colors: { [string]: Color3 } = {}
			for index, spec in buttons do
				local button = Widgets.button(frame, "", spec.colorHex)
				button.Name = spec.name
				button.LayoutOrder = 2 + index
				button.TextSize = 14
				button.Size = UDim2.fromOffset(0, BUTTON_HEIGHT)
				button.AutomaticSize = Enum.AutomaticSize.X
				Widgets.padding(button, 10, 0)
				button.Activated:Connect(function()
					if button:GetAttribute("Enabled") then
						spec.press()
					end
				end)
				made[spec.name] = button
				colors[spec.name] = button.BackgroundColor3
			end
			frame.Parent = page

			return {
				setText = function(titleText: string, detailText: string)
					title.Text = titleText
					detail.Text = detailText
					detail.Visible = detailText ~= ""
				end,
				setButton = function(buttonName: string, labelText: string?, enabled: boolean)
					local button = made[buttonName]
					button.Visible = labelText ~= nil
					button.Text = labelText or ""
					button.AutoButtonColor = enabled
					button:SetAttribute("Enabled", enabled)
					button.BackgroundColor3 = if enabled
						then colors[buttonName]
						else Color3.fromHex(palette.rock)
					button.BackgroundTransparency = if enabled then 0 else 0.45
				end,
				setSwatch = function(colorHex: string)
					swatch.BackgroundColor3 = Color3.fromHex(colorHex)
					swatch.Visible = true
				end,
				setProgress = function(share: number?, colorHex: string?)
					fill.BackgroundColor3 = Color3.fromHex(colorHex or palette.leafLight)
					track.Visible = share ~= nil
					fill.Size = UDim2.fromScale(math.clamp(share or 0, 0, 1), 1)
				end,
				setVisible = function(visible: boolean)
					frame.Visible = visible
				end,
			}
		end

		return { heading = heading, row = row }
	end

	return {
		addTab = addTab,
		open = open,
		close = close,
		current = function(): string?
			return current
		end,
		firstButton = function(): GuiObject
			return if current then tabButtons[current] else closeButton
		end,
	}
end

return MenuPanel
