--!strict
-- The build mode interface: a catalog of structures, the options for one that is already built, a
-- line saying what is going on, and buttons for touch screens. It holds no game rules. BuildController
-- tells it what to show and listens to its buttons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PaintCatalog = require(Shared.Config.PaintCatalog)
local StructureCatalog = require(Shared.Config.StructureCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local BunkerLayout = require(Shared.Util.BunkerLayout)
local MachineFacts = require(Shared.Util.MachineFacts)
local Progression = require(Shared.Util.Progression)
local ItemPicture = require(script.Parent.ItemPicture)
local Tooltip = require(script.Parent.Tooltip)
local Widgets = require(script.Parent.Widgets)

export type Handlers = {
	pick: (structureId: string) -> (),
	action: (name: string) -> (),
	paint: (code: number) -> (),
}

export type Selection = {
	title: string,
	detail: string,
	upgradeLabel: string?, -- Nil when there is nothing to upgrade to.
	sellLabel: string,
	canPaint: boolean,
}

export type BuildPanel = {
	setVisible: (visible: boolean) -> (),
	-- `compact` hides the catalog on touch screens, where it would cover what is being aimed at.
	setPage: (selection: Selection?, touch: boolean, compact: boolean) -> (),
	setHint: (text: string, bad: boolean) -> (),
	setLocks: (isUnlocked: (structureId: string) -> boolean) -> (),
	-- Colors the prices of what the player cannot pay for.
	setAffordable: (canPay: (structureId: string) -> boolean) -> (),
	setPicked: (structureId: string?) -> (),
	-- Whether to offer the colors that come with a pass.
	setExtraPaints: (shown: boolean) -> (),
	setTouchButtons: (names: { string }) -> (),
	firstButton: () -> GuiObject?,
}

local color = UiTheme.color

local CARD_SIZE = Vector2.new(104, 108)
local STRIP_HEIGHT = 178
local TOUCH_ACTIONS = {
	{ name = "Confirm", label = "Place" },
	{ name = "Rotate", label = "Turn" },
	{ name = "Cancel", label = "Stop" },
	{ name = "Select", label = "Select" },
	{ name = "Browse", label = "Items" },
}

-- Categories are grouped to keep the tabs few enough for a phone.
local TABS = {
	{ label = "Rooms", categories = { Structure = true }, collections = false },
	{
		label = "Furniture",
		categories = { Furniture = true, Storage = true },
		collections = false,
	},
	{
		label = "Machines",
		categories = { Power = true, Heat = true, Air = true, Water = true, Food = true },
		collections = false,
	},
	{
		label = "Collections",
		categories = { Structure = true, Furniture = true, Storage = true },
		collections = true,
	},
}

local BuildPanel = {}

function BuildPanel.priceText(cash: number, materials: { [string]: number }): string
	return Progression.costText({ cash = cash, materials = materials })
end

function BuildPanel.new(parent: Instance, handlers: Handlers): BuildPanel
	local gui, root = Widgets.screen(parent, "Build")
	gui.Enabled = false

	local strip = Widgets.panel(root, "Strip")
	Widgets.padding(strip, 8, 8)

	local hint = Widgets.text(root, UiTheme.text.body)
	hint.Name = "Hint"
	hint.Size = UDim2.fromOffset(0, 0)
	hint.AutomaticSize = Enum.AutomaticSize.XY
	Widgets.maxSize(hint, 640)
	hint.TextXAlignment = Enum.TextXAlignment.Center
	hint.BackgroundColor3 = Color3.fromHex(color.surface)
	Widgets.seeThrough(hint, UiTheme.panelTransparency)
	Widgets.rounded(hint, 10)
	Widgets.padding(hint, 14, 8)

	-- Catalog page
	local catalog = Instance.new("Frame")
	catalog.Name = "Catalog"
	catalog.BackgroundTransparency = 1
	catalog.Size = UDim2.fromScale(1, 1)
	catalog.Parent = strip

	-- These scroll on a phone held upright, which has no room for all of them.
	local tabs = Widgets.scroll(catalog, "Tabs", "X")
	tabs.ScrollBarThickness = 0
	tabs.Size = UDim2.new(1, 0, 0, 36)
	Widgets.row(tabs, 6)

	local cards = Widgets.scroll(catalog, "Cards", "X")
	cards.Position = UDim2.fromOffset(0, 40)
	cards.Size = UDim2.new(1, 0, 1, -40)
	Widgets.row(cards, 6).VerticalAlignment = Enum.VerticalAlignment.Top
	Widgets.padding(cards, 3, 3) -- Room for the outline of the picked card.

	local cardOf: { [string]: TextButton } = {}
	local lockOf: { [string]: TextLabel } = {}
	local priceOf: { [string]: TextLabel } = {}
	for order, structure in StructureCatalog do
		local card = Widgets.button(cards, "", color.raised)
		card.Name = structure.id
		card.LayoutOrder = order
		card.Size = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y)
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.fromHex(color.accent)
		stroke.Thickness = 3
		stroke.Enabled = false
		stroke.Parent = card

		local facts = MachineFacts.summary(structure, 1)
		Tooltip.attach(
			card,
			if facts ~= "" then `{structure.description} {facts}.` else structure.description
		)
		local name = Widgets.text(card, 13)
		name.Position = UDim2.fromOffset(4, 46)
		name.Size = UDim2.new(1, -8, 0, 28)
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.Text = structure.displayName
		local price = Widgets.text(card, 13)
		price.Position = UDim2.fromOffset(2, 75)
		price.Size = UDim2.new(1, -4, 0, 30) -- Two lines, for machines that also cost materials.
		price.TextXAlignment = Enum.TextXAlignment.Center
		price.TextColor3 = Color3.fromHex(color.heading)
		price.Text = BuildPanel.priceText(structure.price, structure.materials)
		local lock = Widgets.text(card, 13)
		lock.Size = UDim2.new(1, 0, 0, 46)
		lock.TextXAlignment = Enum.TextXAlignment.Center
		lock.BackgroundTransparency = 0.3
		lock.BackgroundColor3 = Color3.fromHex(color.sunken)
		lock.Text = BunkerLayout.lockText(structure)
		lock.Visible = false
		Widgets.rounded(lock, 10)

		card.Activated:Connect(function()
			handlers.pick(structure.id)
		end)
		cardOf[structure.id] = card
		lockOf[structure.id] = lock
		priceOf[structure.id] = price
	end

	local tabButtons: { TextButton } = {}
	local function openTab(index: number)
		for i, button in tabButtons do
			button.BackgroundColor3 =
				Color3.fromHex(if i == index then color.accent else color.neutral)
		end
		for _, structure in StructureCatalog do
			local card = cardOf[structure.id]
			local shown = TABS[index].categories[structure.category] == true
				and TABS[index].collections == (structure.collection ~= nil)
			card.Visible = shown
			-- Made when first needed, because there are many.
			if shown and not card:FindFirstChild("Picture") then
				local picture = ItemPicture.new(card, "Structure", structure.id)
				picture.Size = UDim2.new(1, 0, 0, 48)
				picture.ZIndex = 0
			end
		end
		cards.CanvasPosition = Vector2.zero
	end
	for index, tab in TABS do
		local button = Widgets.button(tabs, tab.label, color.neutral)
		button.Name = tab.label
		button.LayoutOrder = index
		button.Size = UDim2.fromOffset(87, 36)
		button.TextSize = 14
		button.Activated:Connect(function()
			openTab(index)
		end)
		table.insert(tabButtons, button)
	end
	openTab(1)
	local browse: TextButton? = nil
	for index, entry in { { "Undo", "Undo" }, { "Exit", "Done" }, { "Browse", "Edit built" } } do
		local button = Widgets.button(tabs, entry[2], color.quiet)
		button.Name = entry[1]
		button.LayoutOrder = 10 + index
		button.Size = UDim2.fromOffset(if entry[1] == "Browse" then 90 else 70, 36)
		button.TextSize = 15
		if entry[1] == "Browse" then
			browse = button
		end
		button.Activated:Connect(function()
			handlers.action(entry[1])
		end)
	end

	-- Page for a structure that is already built
	local selected = Instance.new("Frame")
	selected.Name = "Selected"
	selected.BackgroundTransparency = 1
	selected.Size = UDim2.fromScale(1, 1)
	selected.Visible = false
	selected.Parent = strip

	local title = Widgets.text(selected, UiTheme.text.heading, "Bold")
	title.Size = UDim2.new(1, 0, 0, 24)
	local detail = Widgets.text(selected, 14)
	detail.Position = UDim2.fromOffset(0, 24)
	detail.Size = UDim2.new(1, 0, 0, 20)
	detail.TextWrapped = false
	detail.TextTruncate = Enum.TextTruncate.AtEnd

	local actions = Widgets.scroll(selected, "Actions", "X")
	actions.ScrollBarThickness = 0
	actions.Position = UDim2.fromOffset(0, 50)
	actions.Size = UDim2.new(1, 0, 0, 44)
	Widgets.row(actions, 6)
	local actionButtons: { [string]: TextButton } = {}
	for index, entry in
		{
			{ "Move", "Move", color.neutral },
			{ "Upgrade", "Upgrade", color.positive },
			{ "Sell", "Sell", color.accent },
			{ "Deselect", "Back", color.quiet },
		}
	do
		local button = Widgets.button(actions, entry[2], entry[3])
		button.Name = entry[1]
		button.LayoutOrder = index
		button.Size = UDim2.fromOffset(74, 44)
		button.AutomaticSize = Enum.AutomaticSize.X
		button.TextSize = 15
		Widgets.padding(button, 10, 0)
		button.Activated:Connect(function()
			handlers.action(entry[1])
		end)
		actionButtons[entry[1]] = button
	end

	local swatches = Widgets.scroll(selected, "Paint", "X")
	swatches.Position = UDim2.fromOffset(0, 100)
	swatches.Size = UDim2.new(1, 0, 0, 48)
	Widgets.row(swatches, 6)
	local extraPaints: { TextButton } = {}
	local function swatch(code: number, colorHex: string, text: string, isExtra: boolean?)
		local button = Widgets.button(swatches, text, colorHex)
		button.Name = `Paint{code}`
		button.LayoutOrder = code
		button.Size = UDim2.fromOffset(if text == "" then 44 else 84, 44)
		button.TextSize = 13
		button.Activated:Connect(function()
			handlers.paint(code)
		end)
		if isExtra then
			button.Visible = false
			table.insert(extraPaints, button)
		end
	end
	swatch(0, color.neutral, "No paint")
	for _, paint in PaintCatalog do
		swatch(paint.code, paint.colorHex, "", paint.isExtra)
	end

	-- Buttons for thumbs, above and beside Roblox's jump button.
	local thumbs = Instance.new("Frame")
	thumbs.Name = "Touch"
	thumbs.BackgroundTransparency = 1
	thumbs.AnchorPoint = Vector2.new(1, 1)
	thumbs.Position = UDim2.new(1, -136, 1, -24)
	thumbs.Size = UDim2.fromOffset(280, 80)
	local thumbRow = Widgets.row(thumbs, 10)
	thumbRow.HorizontalAlignment = Enum.HorizontalAlignment.Right
	thumbs.Parent = root
	local thumbButtons: { [string]: TextButton } = {}
	for index, entry in TOUCH_ACTIONS do
		local main = entry.name == "Confirm" or entry.name == "Select"
		local button =
			Widgets.button(thumbs, entry.label, if main then color.accent else color.quiet)
		button.Name = entry.name
		button.LayoutOrder = -index
		button.Size = if main then UDim2.fromOffset(84, 80) else UDim2.fromOffset(68, 60)
		button.Visible = false
		button.Activated:Connect(function()
			-- Selecting is the same press as confirming, with nothing in hand.
			handlers.action(if entry.name == "Select" then "Confirm" else entry.name)
		end)
		thumbButtons[entry.name] = button
	end

	local function setPage(selection: Selection?, touch: boolean, compact: boolean)
		catalog.Visible = selection == nil
		selected.Visible = selection ~= nil
		strip.Visible = selection ~= nil or not (touch and compact)
		if browse then
			browse.Visible = touch
		end
		if selection then
			title.Text = selection.title
			detail.Text = selection.detail
			actionButtons.Upgrade.Visible = selection.upgradeLabel ~= nil
			actionButtons.Upgrade.Text = selection.upgradeLabel or ""
			actionButtons.Sell.Text = selection.sellLabel
			swatches.Visible = selection.canPaint
		end
		-- Thumbs need the bottom of a phone screen, so the strip moves to the top there.
		if touch then
			strip.AnchorPoint = Vector2.new(0.5, 0)
			strip.Position = UDim2.new(0.5, 0, 0, 58)
			strip.Size = UDim2.new(1, -24, 0, STRIP_HEIGHT)
			hint.AnchorPoint = Vector2.new(0.5, 0)
			hint.Position =
				UDim2.new(0.5, 0, 0, if strip.Visible then 58 + STRIP_HEIGHT + 6 else 58)
		else
			strip.AnchorPoint = Vector2.new(0.5, 1)
			strip.Position = UDim2.new(0.5, 0, 1, -12)
			strip.Size = UDim2.new(0.9, 0, 0, STRIP_HEIGHT)
			hint.AnchorPoint = Vector2.new(0.5, 1)
			hint.Position = UDim2.new(0.5, 0, 1, -12 - STRIP_HEIGHT - 8)
		end
	end
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(780, STRIP_HEIGHT)
	limit.Parent = strip

	return {
		setVisible = function(visible: boolean)
			gui.Enabled = visible
		end,
		setPage = setPage,
		setHint = function(text: string, bad: boolean)
			hint.Text = text
			hint.Visible = text ~= ""
			hint.TextColor3 = Color3.fromHex(if bad then color.bad else color.text)
		end,
		setLocks = function(isUnlocked: (structureId: string) -> boolean)
			for _, structure in StructureCatalog do
				lockOf[structure.id].Visible = not isUnlocked(structure.id)
			end
		end,
		setAffordable = function(canPay: (structureId: string) -> boolean)
			for id, price in priceOf do
				price.TextColor3 = Color3.fromHex(if canPay(id) then color.heading else color.bad)
			end
		end,
		setPicked = function(structureId: string?)
			for id, card in cardOf do
				(card:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled = id == structureId
			end
		end,
		setExtraPaints = function(shown: boolean)
			for _, button in extraPaints do
				button.Visible = shown
			end
		end,
		setTouchButtons = function(names: { string })
			for name, button in thumbButtons do
				button.Visible = table.find(names, name) ~= nil
			end
		end,
		firstButton = function(): GuiObject?
			if selected.Visible then
				return actionButtons.Move
			end
			for _, structure in StructureCatalog do
				if cardOf[structure.id].Visible then
					return cardOf[structure.id]
				end
			end
			return nil
		end,
	}
end

return BuildPanel
