--!strict
-- A searchable collection of cards with the details of one beside them. The encyclopedias use it. It
-- knows nothing about what it shows. On narrow screens the details take the place of the cards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UiTheme = require(Shared.Config.UiTheme)
local ItemIndex = require(Shared.Util.ItemIndex)
local Screen = require(script.Parent.Screen)
local Widgets = require(script.Parent.Widgets)

export type Entry = {
	key: string,
	title: string,
	colorHex: string, -- The stripe on its card.
	search: string,
	-- Adds a picture to a card or to the details. The browser sets its size and position.
	picture: (parent: Instance) -> GuiObject,
}
-- One way of putting the cards in groups. Groups stand in order of `order`.
export type Grouping = {
	label: string,
	groupOf: (key: string) -> (string, number),
}
export type Filter = {
	label: string,
	choices: { string },
	allows: (key: string, choice: string) -> boolean,
}
export type Detail = {
	title: string,
	tag: string,
	colorHex: string,
	text: string,
	facts: { ItemIndex.Fact },
}
export type Spec = {
	hint: string, -- In the empty search box.
	note: string?, -- Above the cards.
	entries: { Entry },
	groupings: { Grouping },
	filters: { Filter },
	statusOf: (key: string) -> (string, string), -- Words and their color.
	detailOf: (key: string) -> Detail,
	-- Instead of a large copy of the card's picture.
	detailPicture: ((parent: Instance, key: string) -> GuiObject)?,
	-- One button in the details.
	action: {
		labelOf: (key: string) -> (string, boolean), -- And whether it can be pressed.
		press: (key: string) -> (),
	}?,
}

local CARD = Vector2.new(112, 116)
local DETAIL_WIDTH = 270
local ANY = "Any"
local GAP = 8

local color = UiTheme.color

type Card = { button: TextButton, status: TextLabel, stroke: UIStroke }
type Group = { frame: Frame, heading: TextLabel, cards: Frame }

local CatalogBrowser = {}

-- Fills `page` and returns what brings it up to date.
function CatalogBrowser.new(page: GuiObject, spec: Spec): () -> ()
	local typed = ""
	local grouping = 1
	local chosen: { [string]: number } = {} -- By filter, 0 for any.
	local open: string? = nil
	local arrange: () -> ()
	local refresh: () -> ()

	local tools = Widgets.scroll(page, "Tools", "X")
	tools.Size = UDim2.new(1, 0, 0, UiTheme.tapSize + 6)
	tools.ScrollBarThickness = 0
	Widgets.row(tools, 6)
	Widgets.padding(tools, 3, 0)
	local box = Widgets.search(tools, spec.hint, function(text: string)
		typed = text
		arrange()
	end)
	box.LayoutOrder = 1
	box.Size = UDim2.fromOffset(190, UiTheme.tapSize - 4)

	-- Each press goes to the next choice, which works the same with a finger, a mouse and a gamepad.
	local function cycler(order: number, name: string, textOf: () -> string, press: () -> ())
		local button = Widgets.fittedButton(tools, textOf(), color.neutral)
		button.Name = name
		button.LayoutOrder = order
		button.TextSize = UiTheme.text.small
		button.Size = UDim2.fromOffset(0, UiTheme.tapSize - 4)
		button.Activated:Connect(function()
			press()
			button.Text = textOf()
			arrange()
		end)
	end
	if #spec.groupings > 1 then
		cycler(2, "Group", function(): string
			return `By {spec.groupings[grouping].label}`
		end, function()
			grouping = grouping % #spec.groupings + 1
		end)
	end
	for index, filter in spec.filters do
		chosen[filter.label] = 0
		cycler(2 + index, filter.label, function(): string
			return `{filter.label}: {filter.choices[chosen[filter.label]] or ANY}`
		end, function()
			chosen[filter.label] = (chosen[filter.label] + 1) % (#filter.choices + 1)
		end)
	end

	local list = Widgets.scroll(page, "List", "Y")
	list.Position = UDim2.fromOffset(0, UiTheme.tapSize + 6 + GAP)
	Widgets.column(list, 6)
	Widgets.padding(list, 4, 4)
	if spec.note then
		local note = Widgets.line(list, -1, UiTheme.text.small, nil, color.muted)
		note.Name = "Note"
		note.Size = UDim2.new(1, -8, 0, 0)
		note.Text = spec.note
	end
	local nothing = Widgets.line(list, 0, UiTheme.text.body, nil, color.muted)
	nothing.Name = "Nothing"
	nothing.Text = "Nothing matches. Try fewer words, or set the filters to Any."

	-- Details
	local detail = Instance.new("Frame")
	detail.Name = "Detail"
	detail.BackgroundColor3 = Color3.fromHex(color.raised)
	detail.BorderSizePixel = 0
	detail.AnchorPoint = Vector2.new(1, 0)
	Widgets.rounded(detail, UiTheme.corner.medium)
	Widgets.padding(detail, 12, 10)
	detail.Parent = page
	local back = Widgets.fittedButton(detail, "Back", color.accent)
	back.Name = "Back"
	back.AnchorPoint = Vector2.new(1, 0)
	back.Position = UDim2.fromScale(1, 0)
	back.ZIndex = 2
	local content = Widgets.scroll(detail, "Content", "Y")
	content.Size = UDim2.fromScale(1, 1)
	Widgets.column(content, 6)
	local pictureHolder = Widgets.group(content, "PictureHolder")
	pictureHolder.LayoutOrder = 1
	pictureHolder.Size = UDim2.new(1, 0, 0, 120)
	local title = Widgets.line(content, 2, UiTheme.text.heading, "Bold")
	title.Name = "Title"
	title.Size = UDim2.new(1, -8, 0, 0)
	local tag = Widgets.line(content, 3, UiTheme.text.small, "Bold")
	tag.Name = "Tag"
	local status = Widgets.line(content, 4, UiTheme.text.small, "Bold")
	status.Name = "Status"
	local action = spec.action
	local actionButton: TextButton? = nil
	if action then
		local button = Widgets.button(content, "", color.accent)
		button.Name = "Action"
		button.LayoutOrder = 5
		button.Size = UDim2.new(1, -8, 0, UiTheme.tapSize)
		button.Activated:Connect(function()
			if open and button:GetAttribute("Enabled") then
				action.press(open)
				refresh()
			end
		end)
		actionButton = button
	end
	local text = Widgets.line(content, 6, UiTheme.text.small)
	text.Name = "Text"
	text.Size = UDim2.new(1, -8, 0, 0)
	local facts: { TextLabel } = {}
	local pictured: string? = nil

	local function showDetail()
		local compact = Screen.isCompact()
		detail.Visible = open ~= nil
		list.Visible = not (compact and open ~= nil)
		tools.Visible = list.Visible
		back.Visible = compact
		if not open then
			return
		end
		local entry: Entry? = nil
		for _, candidate in spec.entries do
			if candidate.key == open then
				entry = candidate
			end
		end
		if entry and pictured ~= open then
			pictured = open
			pictureHolder:ClearAllChildren()
			local own = spec.detailPicture
			local picture = if own then own(pictureHolder, open) else entry.picture(pictureHolder)
			picture.AnchorPoint = Vector2.new(0.5, 0.5)
			picture.Position = UDim2.fromScale(0.5, 0.5)
			if own or picture:IsA("ViewportFrame") then
				picture.Size = UDim2.fromScale(1, 1)
			else
				picture.Size = UDim2.fromOffset(96, 96)
			end
			content.CanvasPosition = Vector2.zero
		end
		local shown = spec.detailOf(open)
		title.Text = shown.title
		tag.Text = shown.tag
		tag.TextColor3 = Color3.fromHex(shown.colorHex)
		text.Text = shown.text
		local words, wordColor = spec.statusOf(open)
		status.Text = words
		status.TextColor3 = Color3.fromHex(wordColor)
		if action and actionButton then
			local label, enabled = action.labelOf(open)
			actionButton.Text = label
			Widgets.setEnabled(actionButton, enabled, color.accent)
		end
		for index, fact in shown.facts do
			local label = facts[index]
			if not label then
				label = Widgets.line(content, 10 + index, UiTheme.text.small, nil, color.muted)
				label.Name = "Fact"
				label.Size = UDim2.new(1, -8, 0, 0)
				label.RichText = true
				facts[index] = label
			end
			label.Visible = true
			label.Text = `<font color="{color.heading}">{fact.label}:</font> {fact.value}`
		end
		for index = #shown.facts + 1, #facts do
			facts[index].Visible = false
		end
	end

	-- Cards
	local cards: { [string]: Card } = {}
	local function choose(key: string?)
		open = key
		for other, card in cards do
			card.stroke.Enabled = other == key
		end
		arrange()
	end
	back.Activated:Connect(function()
		choose(nil)
	end)
	for index, entry in spec.entries do
		local button = Widgets.button(list, "", color.raised)
		button.Name = entry.key
		button.LayoutOrder = index
		button.ClipsDescendants = true
		local picture = entry.picture(button)
		picture.AnchorPoint = Vector2.new(0.5, 0)
		picture.Position = UDim2.new(0.5, 0, 0, 6)
		picture.Size = UDim2.fromOffset(58, 58)
		local stripe = Instance.new("Frame")
		stripe.Name = "Stripe"
		stripe.BackgroundColor3 = Color3.fromHex(entry.colorHex)
		stripe.BorderSizePixel = 0
		stripe.AnchorPoint = Vector2.new(0.5, 0)
		stripe.Position = UDim2.new(0.5, 0, 0, 66)
		stripe.Size = UDim2.new(1, -24, 0, 3)
		stripe.Parent = button
		local name = Widgets.text(button, UiTheme.smallestText, "Bold")
		name.Position = UDim2.fromOffset(4, 70)
		name.Size = UDim2.new(1, -8, 0, 28)
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.Text = entry.title
		local state = Widgets.text(button, UiTheme.smallestText)
		state.Name = "Status"
		state.Position = UDim2.fromOffset(2, 97)
		state.Size = UDim2.new(1, -4, 0, 16)
		state.TextXAlignment = Enum.TextXAlignment.Center
		state.TextWrapped = false
		state.TextTruncate = Enum.TextTruncate.AtEnd
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.fromHex(color.accent)
		stroke.Thickness = 3
		stroke.Enabled = false
		stroke.Parent = button
		button.Activated:Connect(function()
			choose(entry.key)
		end)
		-- On a wide screen the details follow a gamepad's selection.
		button.SelectionGained:Connect(function()
			if
				not Screen.isCompact()
				and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
			then
				choose(entry.key)
			end
		end)
		cards[entry.key] = { button = button, status = state, stroke = stroke }
	end

	local groups: { [string]: Group } = {}
	local function groupFor(name: string): Group
		local found = groups[name]
		if found then
			return found
		end
		local frame = Widgets.group(list, "Group")
		frame.Size = UDim2.new(1, -8, 0, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		Widgets.column(frame, 4)
		local heading = Widgets.line(frame, 1, UiTheme.text.body, "Bold", color.heading)
		local holder = Widgets.group(frame, "Cards")
		holder.LayoutOrder = 2
		holder.Size = UDim2.fromScale(1, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		local grid = Instance.new("UIGridLayout")
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.CellSize = UDim2.fromOffset(CARD.X, CARD.Y)
		grid.CellPadding = UDim2.fromOffset(6, 6)
		grid.Parent = holder
		local new = { frame = frame, heading = heading, cards = holder }
		groups[name] = new
		return new
	end

	local function isAllowed(entry: Entry): boolean
		for _, filter in spec.filters do
			local choice = filter.choices[chosen[filter.label]]
			if choice and not filter.allows(entry.key, choice) then
				return false
			end
		end
		return ItemIndex.matches(entry.search, typed)
	end

	-- What decides where the cards are, so that nothing moves while none of it changes.
	local arranged = ""

	arrange = function()
		local compact = Screen.isCompact()
		local side = if open and not compact then DETAIL_WIDTH + GAP else 0
		list.Size = UDim2.new(1, -side, 1, -UiTheme.tapSize - 6 - GAP)
		detail.Position = if compact
			then UDim2.fromScale(1, 0)
			else UDim2.new(1, 0, 0, UiTheme.tapSize + 6 + GAP)
		detail.Size = if compact
			then UDim2.fromScale(1, 1)
			else UDim2.new(0, DETAIL_WIDTH, 1, -UiTheme.tapSize - 6 - GAP)

		local places: { string } = {}
		local counts: { [string]: number } = {}
		local orders: { [string]: number } = {}
		local placeOf: { [string]: string } = {}
		for _, entry in spec.entries do
			if isAllowed(entry) then
				local name, groupOrder = spec.groupings[grouping].groupOf(entry.key)
				counts[name] = (counts[name] or 0) + 1
				orders[name] = math.min(orders[name] or math.huge, groupOrder)
				placeOf[entry.key] = name
				table.insert(places, `{entry.key}={name}`)
			end
		end
		local signature = table.concat(places, "|")
		if signature ~= arranged then
			arranged = signature
			for _, group in groups do
				group.frame.Visible = false
			end
			for name, count in counts do
				local group = groupFor(name)
				group.frame.Visible = true
				group.frame.LayoutOrder = orders[name]
				group.heading.Text = `{name} ({count})`
			end
			for _, entry in spec.entries do
				local place = placeOf[entry.key]
				local card = cards[entry.key]
				card.button.Visible = place ~= nil
				if place then
					card.button.Parent = groupFor(place).cards
				end
			end
			nothing.Visible = #places == 0
		end
		showDetail()
	end

	refresh = function()
		for key, card in cards do
			local words, wordColor = spec.statusOf(key)
			card.status.Text = words
			card.status.TextColor3 = Color3.fromHex(wordColor)
		end
		arrange()
	end
	Screen.Changed:Connect(arrange)
	return refresh
end

return CatalogBrowser
