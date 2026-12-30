--!strict
-- What a player reads about disasters: the time until the next one, the warning with its checklist,
-- a big announcement, and the results. DisasterController decides what each says.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.WorldConfig)
local Widgets = require(script.Parent.Widgets)

local palette = WorldConfig.palette
local GOOD, WARN, BAD = "#8FE08A", "#FFD36B", "#FF8A75"
local TOP = 54
local WIDTH = 400
local MOST_CHECKS = 3
local SMALL_HEIGHT = 520

export type Mood = "Good" | "Warn" | "Bad"
export type Warning = {
	name: string,
	colorHex: string,
	countdown: string,
	phase: string,
	advice: string?,
	status: string?,
	mood: Mood,
	checks: { { label: string, done: boolean } },
	warmth: number?, -- From 0 to 100.
}
export type Results = {
	title: string,
	good: boolean,
	lines: { string },
	reward: string?,
}

export type DisasterPanel = {
	showNext: (text: string?) -> (),
	showWarning: (warning: Warning?) -> (),
	announce: (title: string, detail: string, colorHex: string, seconds: number) -> (),
	showResults: (results: Results) -> (),
	hideResults: () -> (),
	-- Called with the lowest point that is in use, whenever it changes.
	onHeight: (listener: (bottom: number) -> ()) -> (),
}

local DisasterPanel = {}

local moods: { [string]: string } = { Good = GOOD, Warn = WARN, Bad = BAD }

local function column(parent: Instance, gap: number)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, gap)
	layout.Parent = parent
end

local function line(parent: Instance, order: number, size: number, colorHex: string): TextLabel
	local label = Widgets.text(parent, size)
	label.LayoutOrder = order
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.TextColor3 = Color3.fromHex(colorHex)
	return label
end

local function maxWidth(object: GuiObject, width: number)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(width, math.huge)
	limit.Parent = object
end

function DisasterPanel.new(playerGui: Instance, onClose: () -> ()): DisasterPanel
	local gui = Widgets.screen(playerGui, "Disaster")
	gui.DisplayOrder = 2

	local nextText = Widgets.text(gui, 14)
	nextText.Name = "Next"
	nextText.AnchorPoint = Vector2.new(0.5, 0)
	nextText.Position = UDim2.new(0.5, 0, 0, TOP - 2)
	nextText.AutomaticSize = Enum.AutomaticSize.XY
	nextText.TextWrapped = false
	nextText.BackgroundColor3 = Color3.fromHex(palette.bedrock)
	nextText.BackgroundTransparency = 0.35
	Widgets.rounded(nextText, 8)
	Widgets.padding(nextText, 8, 3)
	nextText.Visible = false

	local banner = Widgets.panel(gui, "Warning")
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, TOP)
	banner.Size = UDim2.fromScale(0.92, 0)
	banner.AutomaticSize = Enum.AutomaticSize.Y
	banner.Active = false
	banner.Visible = false
	maxWidth(banner, WIDTH)
	Widgets.padding(banner, 12, 7)
	column(banner, 2)
	local edge = Instance.new("UIStroke")
	edge.Thickness = 2
	edge.Parent = banner

	local head = Instance.new("Frame")
	head.Name = "Head"
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0, 26)
	head.LayoutOrder = 1
	head.Parent = banner
	local name = Widgets.text(head, 20)
	name.Name = "DisasterName"
	name.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	name.Size = UDim2.new(1, -120, 1, 0)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.TextWrapped = false
	local countdown = Widgets.text(head, 18)
	countdown.Name = "Countdown"
	countdown.AnchorPoint = Vector2.new(1, 0)
	countdown.Position = UDim2.fromScale(1, 0)
	countdown.Size = UDim2.new(0, 120, 1, 0)
	countdown.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	countdown.TextXAlignment = Enum.TextXAlignment.Right
	countdown.TextWrapped = false

	local advice = line(banner, 2, 14, palette.cream)
	advice.Name = "Advice"
	local status = line(banner, 3, 15, palette.cream)
	status.Name = "Status"
	status.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	local checks: { TextLabel } = {}
	for i = 1, MOST_CHECKS do
		local label = line(banner, 3 + i, 14, palette.cream)
		label.Name = `Check{i}`
		checks[i] = label
	end
	local warmth = Instance.new("Frame")
	warmth.Name = "Warmth"
	warmth.LayoutOrder = 10
	warmth.Size = UDim2.new(1, 0, 0, 10)
	warmth.BackgroundColor3 = Color3.fromHex(palette.darkMetal)
	warmth.Parent = banner
	Widgets.rounded(warmth, 5)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Parent = warmth
	Widgets.rounded(fill, 5)

	local big = Instance.new("Frame")
	big.Name = "Announcement"
	big.AnchorPoint = Vector2.new(0.5, 0.5)
	big.Position = UDim2.fromScale(0.5, 0.42)
	big.Size = UDim2.fromScale(0.9, 0)
	big.AutomaticSize = Enum.AutomaticSize.Y
	big.BackgroundTransparency = 1
	big.Visible = false
	big.Parent = gui
	maxWidth(big, 620)
	column(big, 2)
	local bigTitle = line(big, 1, 44, palette.cream)
	bigTitle.FontFace = Font.fromEnum(Enum.Font.GothamBlack)
	bigTitle.TextXAlignment = Enum.TextXAlignment.Center
	bigTitle.TextStrokeTransparency = 0.3
	local bigDetail = line(big, 2, 19, palette.cream)
	bigDetail.TextXAlignment = Enum.TextXAlignment.Center
	bigDetail.TextStrokeTransparency = 0.4

	-- Above the menu, because it comes only once.
	local resultGui = Widgets.screen(playerGui, "DisasterResults")
	resultGui.DisplayOrder = 8
	resultGui.Enabled = false
	local card = Widgets.panel(resultGui, "Card")
	card.Size = UDim2.fromScale(0.9, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundTransparency = 0.04
	maxWidth(card, 380)
	Widgets.padding(card, 16, 12)
	column(card, 6)
	local title = line(card, 1, 24, palette.cream)
	title.Name = "Title"
	title.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	title.TextXAlignment = Enum.TextXAlignment.Center
	local body = line(card, 2, 16, palette.cream)
	body.Name = "Body"
	body.LineHeight = 1.15
	local reward = line(card, 3, 18, palette.lamp)
	reward.Name = "Reward"
	reward.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	reward.TextXAlignment = Enum.TextXAlignment.Center
	local close = Widgets.button(card, "Continue", palette.leafLight)
	close.Name = "Close"
	close.LayoutOrder = 4
	close.Size = UDim2.fromOffset(160, 44)
	close.Activated:Connect(function()
		onClose()
	end)

	-- Messages about rewards arrive at the top at the same time, and small screens have no room for
	-- both there.
	local function placeCard()
		local small = resultGui.AbsoluteSize.Y < SMALL_HEIGHT
		card.AnchorPoint = Vector2.new(0.5, if small then 1 else 0.5)
		card.Position = if small then UDim2.new(0.5, 0, 1, -10) else UDim2.fromScale(0.5, 0.52)
	end
	resultGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeCard)
	placeCard()

	local listener: ((number) -> ())? = nil
	local function tellHeight()
		if listener then
			listener(
				if banner.Visible
					then TOP + banner.AbsoluteSize.Y + 6
					elseif nextText.Visible then TOP + 26
					else TOP + 2
			)
		end
	end
	banner:GetPropertyChangedSignal("AbsoluteSize"):Connect(tellHeight)
	banner:GetPropertyChangedSignal("Visible"):Connect(tellHeight)
	nextText:GetPropertyChangedSignal("Visible"):Connect(tellHeight)

	local announced = 0

	return {
		showNext = function(text: string?)
			nextText.Visible = text ~= nil
			nextText.Text = text or ""
		end,
		showWarning = function(warning: Warning?)
			banner.Visible = warning ~= nil
			if not warning then
				return
			end
			edge.Color = Color3.fromHex(warning.colorHex)
			name.Text = warning.name
			name.TextColor3 = Color3.fromHex(warning.colorHex)
			countdown.Text = `{warning.phase} {warning.countdown}`
			advice.Visible = warning.advice ~= nil
			advice.Text = warning.advice or ""
			status.Visible = warning.status ~= nil
			status.Text = warning.status or ""
			status.TextColor3 = Color3.fromHex(moods[warning.mood])
			for i, label in checks do
				local check = warning.checks[i]
				label.Visible = check ~= nil
				if check then
					label.Text = `{if check.done then "Ready" else "To do"}: {check.label}`
					label.TextColor3 = Color3.fromHex(if check.done then GOOD else WARN)
				end
			end
			warmth.Visible = warning.warmth ~= nil
			local share = (warning.warmth or 0) / 100
			fill.Size = UDim2.fromScale(share, 1)
			fill.BackgroundColor3 = Color3.fromHex("#6BC6F0"):Lerp(Color3.fromHex("#FFA24F"), share)
		end,
		announce = function(text: string, detail: string, colorHex: string, seconds: number)
			announced += 1
			local count = announced
			bigTitle.Text = text
			bigTitle.TextColor3 = Color3.fromHex(colorHex)
			bigDetail.Text = detail
			big.Visible = true
			task.delay(seconds, function()
				if count == announced then
					big.Visible = false
				end
			end)
		end,
		showResults = function(results: Results)
			title.Text = results.title
			title.TextColor3 = Color3.fromHex(if results.good then GOOD else BAD)
			body.Text = table.concat(results.lines, "\n")
			reward.Visible = results.reward ~= nil
			reward.Text = results.reward or ""
			resultGui.Enabled = true
		end,
		hideResults = function()
			resultGui.Enabled = false
		end,
		onHeight = function(new: (number) -> ())
			listener = new
			tellHeight()
		end,
	}
end

return DisasterPanel
