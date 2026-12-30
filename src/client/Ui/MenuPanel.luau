--!strict
-- The menu window: a list of pages, and the open one beside it. On narrow screens the list becomes a strip
-- above the page. It holds no game rules. Each page in src/client/Pages fills itself the first time it is
-- opened and brings itself up to date after that. Rows are made once and then changed in place, so a
-- gamepad selection or a finger on a button is never lost.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UiTheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UiTheme)
local Icons = require(script.Parent.Icons)
local ItemPicture = require(script.Parent.ItemPicture)
local Screen = require(script.Parent.Screen)
local Tooltip = require(script.Parent.Tooltip)
local Widgets = require(script.Parent.Widgets)

export type ButtonSpec = { name: string, colorHex: string, press: () -> () }
export type Row = {
	setText: (title: string, detail: string) -> (),
	-- Nil hides the button. A disabled one stays readable, and pressing it does nothing.
	setButton: (name: string, label: string?, enabled: boolean, colorHex: string?) -> (),
	-- From 0 to 1, or nil for no bar.
	setProgress: (share: number?, colorHex: string?) -> (),
	-- The colored square in front, which appears when it is first set.
	setSwatch: (colorHex: string) -> (),
	setVisible: (visible: boolean) -> (),
	-- A picture of an item in front of the text. `kind` is one from ItemIndex.
	addPicture: (kind: string, id: string) -> (),
	-- Where a page may add something of its own, in front of the text.
	addFront: (object: GuiObject) -> (),
}
export type Tab = {
	heading: (text: string) -> TextLabel,
	note: (text: string) -> TextLabel,
	row: (name: string, swatchHex: string?, buttons: { ButtonSpec }) -> Row,
	-- Numbers with a label under each, side by side. Returns what sets one of them.
	tiles: (labels: { string }) -> (label: string, value: string) -> (),
	-- The page itself, for one that lays out its own content.
	page: GuiObject,
}
export type PageSpec = {
	name: string,
	label: string,
	icon: string,
	section: string,
	fills: boolean?, -- It takes exactly the room there is and scrolls by itself.
	-- Fills the page, and returns what brings it up to date.
	build: (tab: Tab) -> () -> (),
}
export type MenuPanel = {
	addPage: (spec: PageSpec) -> (),
	open: (name: string) -> (),
	close: () -> (),
	-- The name of the open page, or nil when the window is closed.
	current: () -> string?,
	-- Moves this many pages on in the list.
	step: (by: number) -> (),
	refresh: () -> (),
	-- A dot that says something waits on this page.
	setBadge: (name: string, on: boolean) -> (),
	setMoney: (cash: string, bag: string, bagFull: boolean) -> (),
	-- The time a disaster leaves, or nil.
	setAlert: (text: string?, colorHex: string) -> (),
	setHint: (text: string?) -> (),
	-- Where a gamepad starts.
	firstButton: () -> GuiObject,
}

type Page = {
	spec: PageSpec,
	button: TextButton,
	icon: GuiObject,
	badge: Frame,
	frame: GuiObject,
	update: (() -> ())?,
}

local MAX_SIZE = Vector2.new(940, 600)
local HEADER_HEIGHT = UiTheme.tapSize
local SIDE_WIDTH = 168
local STRIP_HEIGHT = 44
local PICTURE_SIZE = 52
local TILE_HEIGHT = 58
local GAP = 8

local color = UiTheme.color

local MenuPanel = {}

local function newTab(page: GuiObject): Tab
	local count = 0
	local function nextOrder(): number
		count += 1
		return count
	end

	local function heading(text: string): TextLabel
		local label = Widgets.line(page, nextOrder(), UiTheme.text.label, "Bold", color.heading)
		label.Name = "Heading"
		label.Size = UDim2.new(1, -10, 0, 0)
		label.Text = text
		return label
	end

	local function note(text: string): TextLabel
		local label = Widgets.line(page, nextOrder(), UiTheme.text.small, nil, color.muted)
		label.Name = "Note"
		label.Size = UDim2.new(1, -10, 0, 0)
		label.Text = text
		return label
	end

	local function tiles(labels: { string }): (string, string) -> ()
		local holder = Widgets.group(page, "Tiles")
		holder.LayoutOrder = nextOrder()
		holder.Size = UDim2.new(1, -10, 0, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		local grid = Instance.new("UIGridLayout")
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.CellPadding = UDim2.fromOffset(6, 6)
		grid.Parent = holder
		local function arrange()
			local columns = if Screen.isCompact() then 2 else 3
			grid.CellSize = UDim2.new(1 / columns, -6 * (columns - 1) / columns, 0, TILE_HEIGHT)
		end
		Screen.Changed:Connect(arrange)
		arrange()
		local values: { [string]: TextLabel } = {}
		for order, label in labels do
			local tile = Instance.new("Frame")
			tile.Name = label
			tile.LayoutOrder = order
			tile.BackgroundColor3 = Color3.fromHex(color.raised)
			Widgets.rounded(tile, UiTheme.corner.medium)
			Widgets.padding(tile, 10, 6)
			local value = Widgets.text(tile, UiTheme.text.heading, "Bold")
			value.Name = "Value"
			value.Size = UDim2.new(1, 0, 0, 24)
			value.TextWrapped = false
			value.TextTruncate = Enum.TextTruncate.AtEnd
			local under = Widgets.text(tile, UiTheme.smallestText)
			under.TextColor3 = Color3.fromHex(color.muted)
			under.Position = UDim2.fromOffset(0, 26)
			under.Size = UDim2.new(1, 0, 0, 18)
			under.TextWrapped = false
			under.TextTruncate = Enum.TextTruncate.AtEnd
			under.Text = label
			values[label] = value
			tile.Parent = holder
		end
		return function(label: string, value: string)
			values[label].Text = value
		end
	end

	local function row(rowName: string, swatchHex: string?, buttons: { ButtonSpec }): Row
		local frame = Instance.new("Frame")
		frame.Name = rowName
		frame.LayoutOrder = nextOrder()
		frame.BackgroundColor3 = Color3.fromHex(color.raised)
		frame.BorderSizePixel = 0
		frame.Size = UDim2.new(1, -10, 0, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		Widgets.rounded(frame, UiTheme.corner.medium)
		Widgets.padding(frame, 10, 6)
		local minimum = Instance.new("UISizeConstraint")
		minimum.MinSize = Vector2.new(0, UiTheme.tapSize + 12)
		minimum.Parent = frame
		local stack = Widgets.column(frame, 6)
		stack.VerticalAlignment = Enum.VerticalAlignment.Center

		-- The buttons stand beside the text, or under it when there is no room for both.
		local top = Widgets.group(frame, "Top")
		top.LayoutOrder = 1
		top.Size = UDim2.fromScale(1, 0)
		top.AutomaticSize = Enum.AutomaticSize.Y
		Widgets.row(top, 8)
		local under = Widgets.group(frame, "Under")
		under.LayoutOrder = 2
		under.Size = UDim2.new(1, 0, 0, UiTheme.tapSize)
		Widgets.row(under, 6).HorizontalAlignment = Enum.HorizontalAlignment.Right

		local swatch = Instance.new("Frame")
		swatch.Name = "Swatch"
		swatch.LayoutOrder = 1
		swatch.Size = UDim2.fromOffset(18, 18)
		swatch.BackgroundColor3 = Color3.fromHex(swatchHex or color.neutral)
		swatch.BorderSizePixel = 0
		swatch.Visible = swatchHex ~= nil
		Widgets.rounded(swatch, 5)
		swatch.Parent = top

		local words = Widgets.group(top, "Words")
		words.LayoutOrder = 3
		words.AutomaticSize = Enum.AutomaticSize.Y
		local grow = Instance.new("UIFlexItem")
		grow.FlexMode = Enum.UIFlexMode.Fill
		grow.Parent = words
		Widgets.column(words, 4)
		local title = Widgets.line(words, 1, UiTheme.text.body, "Bold")
		title.Name = "Title"
		local detail = Widgets.line(words, 2, UiTheme.text.small, nil, color.muted)
		detail.Name = "Detail"
		local bar = Widgets.bar(words, 8)
		bar.track.LayoutOrder = 3
		bar.track.Visible = false

		local made: { [string]: TextButton } = {}
		local colors: { [string]: string } = {}
		for index, spec in buttons do
			local button = Widgets.fittedButton(top, "", spec.colorHex)
			button.Name = spec.name
			button.LayoutOrder = 3 + index
			button.TextSize = UiTheme.text.small
			button.Activated:Connect(function()
				if button:GetAttribute("Enabled") then
					spec.press()
				end
			end)
			made[spec.name] = button
			colors[spec.name] = spec.colorHex
		end
		local function arrange()
			local below = #buttons > 1 and Screen.isCompact()
			local visible = false
			for _, button in made do
				button.Parent = if below then under else top
				visible = visible or button.Visible
			end
			under.Visible = below and visible
		end
		Screen.Changed:Connect(arrange)
		arrange()
		frame.Parent = page

		return {
			setText = function(titleText: string, detailText: string)
				title.Text = titleText
				detail.Text = detailText
				detail.Visible = detailText ~= ""
			end,
			setButton = function(
				buttonName: string,
				labelText: string?,
				enabled: boolean,
				colorHex: string?
			)
				local button = made[buttonName]
				local visible = labelText ~= nil
				button.Text = labelText or ""
				Widgets.setEnabled(button, enabled, colorHex or colors[buttonName])
				if button.Visible ~= visible then
					button.Visible = visible
					arrange()
				end
			end,
			setSwatch = function(colorHex: string)
				swatch.BackgroundColor3 = Color3.fromHex(colorHex)
				swatch.Visible = true
			end,
			setProgress = function(share: number?, colorHex: string?)
				bar.track.Visible = share ~= nil
				bar.set(share or 0, colorHex or color.good)
			end,
			setVisible = function(visible: boolean)
				frame.Visible = visible
			end,
			addPicture = function(kind: string, id: string)
				local picture = ItemPicture.new(top, kind, id)
				picture.LayoutOrder = 2
				picture.Size = UDim2.fromOffset(PICTURE_SIZE, PICTURE_SIZE)
			end,
			addFront = function(object: GuiObject)
				object.LayoutOrder = 2
				object.Parent = top
			end,
		}
	end

	return { heading = heading, note = note, row = row, tiles = tiles, page = page }
end

function MenuPanel.new(parent: Instance, onChanged: () -> ()): MenuPanel
	local gui, root = Widgets.screen(parent, "Menu", 5)
	gui.Enabled = false

	local window = Widgets.panel(root, "Window", UiTheme.windowTransparency)
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Size = UDim2.new(1, -16, 1, -12)
	Widgets.maxSize(window, MAX_SIZE.X, MAX_SIZE.Y)
	Widgets.padding(window, 12, 10)
	local resting = UDim2.fromScale(0.5, 0.5)

	-- Header
	local header = Widgets.group(window, "Header")
	header.Size = UDim2.new(1, 0, 0, HEADER_HEIGHT)
	local title = Widgets.text(header, UiTheme.text.title, "Bold")
	title.Name = "Title"
	title.TextWrapped = false
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Size = UDim2.fromScale(1, 1)
	local flex = Instance.new("UIFlexItem")
	flex.FlexMode = Enum.UIFlexMode.Fill
	flex.Parent = title
	Widgets.row(header, 6)
	local function chip(name: string, order: number, colorHex: string): TextLabel
		local label = Widgets.tag(header, colorHex)
		label.Name = name
		label.LayoutOrder = order
		label.Size = UDim2.fromOffset(0, 30)
		label.TextSize = UiTheme.text.small
		return label
	end
	local alert = chip("Alert", 2, color.accent)
	alert.Visible = false
	local cash = chip("Cash", 3, color.heading)
	local bag = chip("Bag", 4, color.neutral)
	local closeButton = Widgets.iconButton(header, "Close", color.accent)
	closeButton.Name = "Close"
	closeButton.LayoutOrder = 5
	Tooltip.attach(closeButton, "Close the menu")

	-- The list of pages, in one of two shapes.
	local list = Widgets.scroll(window, "Pages", "Y")
	list.Position = UDim2.fromOffset(0, HEADER_HEIGHT + GAP)
	local listLayout = Widgets.column(list, 4)
	Widgets.padding(list, 3, 3) -- Room for the frame of a selected button.
	local hint = Widgets.text(window, UiTheme.smallestText)
	hint.Name = "Hint"
	hint.TextColor3 = Color3.fromHex(color.muted)
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.fromScale(0, 1)
	hint.Size = UDim2.fromOffset(SIDE_WIDTH, 34)
	hint.Visible = false

	local body = Widgets.group(window, "Body")

	local pages: { [string]: Page } = {}
	local order: { string } = {}
	local captions: { TextLabel } = {}
	local lastSection: string? = nil
	local current: string? = nil
	local hintText: string? = nil

	local function arrange()
		local compact = Screen.isCompact()
		listLayout.FillDirection = if compact
			then Enum.FillDirection.Horizontal
			else Enum.FillDirection.Vertical
		list.ScrollingDirection = if compact
			then Enum.ScrollingDirection.X
			else Enum.ScrollingDirection.Y
		list.AutomaticCanvasSize = if compact then Enum.AutomaticSize.X else Enum.AutomaticSize.Y
		list.ScrollBarThickness = if compact then 0 else 4
		hint.Visible = hintText ~= nil and not compact
		hint.Text = hintText or ""
		local foot = if hint.Visible then 40 else 0
		list.Size = if compact
			then UDim2.new(1, 0, 0, STRIP_HEIGHT + 6)
			else UDim2.new(0, SIDE_WIDTH, 1, -HEADER_HEIGHT - GAP - foot)
		for _, caption in captions do
			caption.Visible = not compact
		end
		for _, page in pages do
			page.button.Size = if compact
				then UDim2.fromOffset(0, STRIP_HEIGHT - 4)
				else UDim2.new(1, -4, 0, 40)
			page.button.AutomaticSize = if compact
				then Enum.AutomaticSize.X
				else Enum.AutomaticSize.None
		end
		title.TextSize = if compact then UiTheme.text.label else UiTheme.text.title
		local top = HEADER_HEIGHT + GAP + (if compact then STRIP_HEIGHT + 6 + GAP else 0)
		local left = if compact then 0 else SIDE_WIDTH + 12
		body.Position = UDim2.fromOffset(left, top)
		body.Size = UDim2.new(1, -left, 1, -top)
	end

	local function refresh()
		local page = if current then pages[current] else nil
		if page and page.update then
			page.update()
		end
	end

	-- Brings the button of the open page into view.
	local function reveal(button: GuiObject)
		local factor = Screen.factor()
		local offset = (button.AbsolutePosition - list.AbsolutePosition) / factor
		local size, room = button.AbsoluteSize / factor, list.AbsoluteSize / factor
		local at = list.CanvasPosition / factor
		if offset.X < 0 or offset.X + size.X > room.X then
			at = Vector2.new(at.X + offset.X - 20, at.Y)
		end
		if offset.Y < 0 or offset.Y + size.Y > room.Y then
			at = Vector2.new(at.X, at.Y + offset.Y - 20)
		end
		list.CanvasPosition = at * factor
	end

	local function open(name: string)
		local page = pages[name]
		local wasOpen = gui.Enabled
		current = name
		Tooltip.clear()
		if not page.update then
			page.update = page.spec.build(newTab(page.frame))
		end
		for other, entry in pages do
			local isOpen = other == name
			entry.frame.Visible = isOpen
			entry.button.BackgroundColor3 =
				Color3.fromHex(if isOpen then color.accent else color.raised)
			local ink = if isOpen then color.onBright else color.text
			entry.button.TextColor3 = Color3.fromHex(ink)
			Icons.recolor(entry.icon, ink)
		end
		title.Text = page.spec.label
		gui.Enabled = true
		refresh()
		if not wasOpen then
			Widgets.appear(window, resting)
			onChanged()
		end
		-- The list has its positions only after it was drawn once.
		task.spawn(function()
			RunService.RenderStepped:Wait()
			RunService.RenderStepped:Wait()
			if current == name then
				reveal(page.button)
			end
		end)
	end

	local function close()
		if current then
			current = nil
			gui.Enabled = false
			Tooltip.clear()
			onChanged()
		end
	end
	closeButton.Activated:Connect(close)
	window.Position = resting

	local function addPage(spec: PageSpec)
		if spec.section ~= lastSection then
			lastSection = spec.section
			local caption = Widgets.text(list, UiTheme.smallestText, "Bold")
			caption.Name = "Section"
			caption.LayoutOrder = #order * 2
			caption.TextColor3 = Color3.fromHex(color.muted)
			caption.Size = UDim2.new(1, 0, 0, 20)
			caption.Text = spec.section
			table.insert(captions, caption)
		end
		table.insert(order, spec.name)
		local button = Widgets.button(list, spec.label, color.raised)
		button.Name = spec.name
		button.LayoutOrder = #order * 2 - 1
		button.TextSize = UiTheme.text.small
		button.TextXAlignment = Enum.TextXAlignment.Left
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 36)
		padding.PaddingRight = UDim.new(0, 12)
		padding.Parent = button
		local icon = Icons.new(button, spec.icon, 20, color.text)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, -28, 0.5, 0)
		local badge = Instance.new("Frame")
		badge.Name = "Badge"
		badge.AnchorPoint = Vector2.new(1, 0.5)
		badge.Position = UDim2.new(1, 6, 0.5, 0)
		badge.Size = UDim2.fromOffset(10, 10)
		badge.BackgroundColor3 = Color3.fromHex(color.good)
		badge.BorderSizePixel = 0
		badge.Visible = false
		Widgets.rounded(badge, 5)
		badge.Parent = button
		button.Activated:Connect(function()
			open(spec.name)
		end)

		local frame: GuiObject
		if spec.fills then
			frame = Widgets.group(body, spec.name)
			frame.Size = UDim2.fromScale(1, 1)
		else
			local scroll = Widgets.scroll(body, spec.name, "Y")
			scroll.Size = UDim2.fromScale(1, 1)
			Widgets.column(scroll, 6)
			Widgets.padding(scroll, 3, 3)
			frame = scroll
		end
		frame.Visible = false
		pages[spec.name] = {
			spec = spec,
			button = button,
			icon = icon,
			badge = badge,
			frame = frame,
			update = nil,
		}
		arrange()
	end

	Screen.Changed:Connect(arrange)
	arrange()

	return {
		addPage = addPage,
		open = open,
		close = close,
		current = function(): string?
			return current
		end,
		step = function(by: number)
			local index = if current then table.find(order, current) else nil
			if index then
				open(order[(index - 1 + by) % #order + 1])
			end
		end,
		refresh = refresh,
		setBadge = function(name: string, on: boolean)
			pages[name].badge.Visible = on
		end,
		setMoney = function(cashText: string, bagText: string, bagFull: boolean)
			cash.Text = cashText
			bag.Text = bagText
			bag.BackgroundColor3 = Color3.fromHex(if bagFull then color.accent else color.neutral)
		end,
		setAlert = function(text: string?, colorHex: string)
			alert.Visible = text ~= nil
			alert.Text = text or ""
			alert.BackgroundColor3 = Color3.fromHex(colorHex)
		end,
		setHint = function(text: string?)
			hintText = text
			arrange()
		end,
		firstButton = function(): GuiObject
			return if current then pages[current].button else closeButton
		end,
	}
end

return MenuPanel
