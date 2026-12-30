--!strict
-- What a player reads about disasters: the time until the next one, the warning with its checklist,
-- a big announcement, and the results. DisasterController decides what each says.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiTheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UiTheme)
local Screen = require(script.Parent.Screen)
local Widgets = require(script.Parent.Widgets)

local color = UiTheme.color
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
	canRepair: boolean, -- Whether there is something to mend.
}
export type Handlers = { close: () -> (), repair: () -> () }

export type DisasterPanel = {
	showNext: (text: string?) -> (),
	showWarning: (warning: Warning?) -> (),
	announce: (title: string, detail: string, colorHex: string, seconds: number) -> (),
	showResults: (results: Results) -> (),
	hideResults: () -> (),
	-- Where a gamepad starts in the results.
	resultButton: () -> GuiObject,
	-- Called with the lowest point that is in use, whenever it changes.
	onHeight: (listener: (bottom: number) -> ()) -> (),
}

local DisasterPanel = {}

local moods: { [string]: string } = { Good = color.good, Warn = color.warn, Bad = color.bad }

local function centered(parent: Instance, gap: number)
	Widgets.column(parent, gap).HorizontalAlignment = Enum.HorizontalAlignment.Center
end

function DisasterPanel.new(playerGui: Instance, handlers: Handlers): DisasterPanel
	local _, root = Widgets.screen(playerGui, "Disaster", 2)

	local nextText = Widgets.text(root, UiTheme.text.small)
	nextText.Name = "Next"
	nextText.AnchorPoint = Vector2.new(0.5, 0)
	nextText.Position = UDim2.new(0.5, 0, 0, TOP - 2)
	nextText.AutomaticSize = Enum.AutomaticSize.XY
	nextText.TextWrapped = false
	nextText.BackgroundColor3 = Color3.fromHex(color.surface)
	Widgets.seeThrough(nextText, 0.3)
	Widgets.rounded(nextText, 8)
	Widgets.padding(nextText, 8, 3)
	nextText.Visible = false

	local banner = Widgets.panel(root, "Warning")
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, TOP)
	banner.Size = UDim2.fromScale(0.92, 0)
	banner.AutomaticSize = Enum.AutomaticSize.Y
	banner.Active = false
	banner.Visible = false
	Widgets.maxSize(banner, WIDTH)
	Widgets.padding(banner, 12, 7)
	centered(banner, 2)
	local edge = Instance.new("UIStroke")
	edge.Name = "Edge"
	edge.Thickness = 2
	edge.Parent = banner

	local head = Instance.new("Frame")
	head.Name = "Head"
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0, 26)
	head.LayoutOrder = 1
	head.Parent = banner
	local name = Widgets.text(head, UiTheme.text.heading, "Bold")
	name.Name = "DisasterName"
	name.Size = UDim2.new(1, -120, 1, 0)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.TextWrapped = false
	local countdown = Widgets.text(head, UiTheme.text.label, "Bold")
	countdown.Name = "Countdown"
	countdown.AnchorPoint = Vector2.new(1, 0)
	countdown.Position = UDim2.fromScale(1, 0)
	countdown.Size = UDim2.new(0, 120, 1, 0)
	countdown.TextXAlignment = Enum.TextXAlignment.Right
	countdown.TextWrapped = false

	local advice = Widgets.line(banner, 2, UiTheme.text.small)
	advice.Name = "Advice"
	local status = Widgets.line(banner, 3, UiTheme.text.small, "Bold")
	status.Name = "Status"
	local checks: { TextLabel } = {}
	for i = 1, MOST_CHECKS do
		local label = Widgets.line(banner, 3 + i, UiTheme.text.small)
		label.Name = `Check{i}`
		checks[i] = label
	end
	local warmth = Widgets.bar(banner, 10)
	warmth.track.Name = "Warmth"
	warmth.track.LayoutOrder = 10

	local big = Instance.new("Frame")
	big.Name = "Announcement"
	big.AnchorPoint = Vector2.new(0.5, 0.5)
	big.Position = UDim2.fromScale(0.5, 0.42)
	big.Size = UDim2.fromScale(0.9, 0)
	big.AutomaticSize = Enum.AutomaticSize.Y
	big.BackgroundTransparency = 1
	big.Visible = false
	big.Parent = root
	Widgets.maxSize(big, 620)
	centered(big, 2)
	local bigTitle = Widgets.line(big, 1, UiTheme.text.display, "Heavy")
	bigTitle.TextXAlignment = Enum.TextXAlignment.Center
	bigTitle.TextStrokeTransparency = 0.3
	local bigDetail = Widgets.line(big, 2, UiTheme.text.heading)
	bigDetail.TextXAlignment = Enum.TextXAlignment.Center
	bigDetail.TextStrokeTransparency = 0.4

	-- Above the menu, because it comes only once.
	local resultGui, resultRoot = Widgets.screen(playerGui, "DisasterResults", 8)
	resultGui.Enabled = false
	local card = Widgets.panel(resultRoot, "Card", UiTheme.windowTransparency)
	card.Size = UDim2.fromScale(0.9, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.maxSize(card, 400)
	Widgets.padding(card, 16, 12)
	centered(card, 6)
	local title = Widgets.line(card, 1, UiTheme.text.title, "Bold")
	title.Name = "Title"
	title.TextXAlignment = Enum.TextXAlignment.Center
	local body = Widgets.line(card, 2, UiTheme.text.body)
	body.Name = "Body"
	body.LineHeight = 1.15
	local reward = Widgets.line(card, 3, UiTheme.text.label, "Bold", color.heading)
	reward.Name = "Reward"
	reward.TextXAlignment = Enum.TextXAlignment.Center
	local choices = Widgets.group(card, "Choices")
	choices.LayoutOrder = 4
	choices.Size = UDim2.new(1, 0, 0, UiTheme.tapSize)
	Widgets.row(choices, 8).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local mend = Widgets.button(choices, "Repair", color.accent)
	mend.Name = "Repair"
	mend.LayoutOrder = 1
	mend.Size = UDim2.fromOffset(130, UiTheme.tapSize)
	mend.Activated:Connect(function()
		handlers.repair()
	end)
	local close = Widgets.button(choices, "Continue", color.positive)
	close.Name = "Close"
	close.LayoutOrder = 2
	close.Size = UDim2.fromOffset(150, UiTheme.tapSize)
	close.Activated:Connect(function()
		handlers.close()
	end)

	-- Messages about rewards arrive at the top at the same time, and small screens have no room for
	-- both there.
	local function placeCard()
		local small = Screen.size().Y < SMALL_HEIGHT
		card.AnchorPoint = Vector2.new(0.5, if small then 1 else 0.5)
		card.Position = if small then UDim2.new(0.5, 0, 1, -10) else UDim2.fromScale(0.5, 0.52)
	end
	Screen.Changed:Connect(placeCard)
	placeCard()

	local listener: ((number) -> ())? = nil
	local function tellHeight()
		if listener then
			listener(
				if banner.Visible
					then TOP + banner.AbsoluteSize.Y / Screen.factor() + 6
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
					label.TextColor3 = Color3.fromHex(if check.done then color.good else color.warn)
				end
			end
			warmth.track.Visible = warning.warmth ~= nil
			-- From cold to warm.
			local share = (warning.warmth or 0) / 100
			warmth.set(share, if share < 0.5 then color.info else color.accent)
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
			title.TextColor3 = Color3.fromHex(if results.good then color.good else color.bad)
			body.Text = table.concat(results.lines, "\n")
			reward.Visible = results.reward ~= nil
			reward.Text = results.reward or ""
			mend.Visible = results.canRepair
			resultGui.Enabled = true
		end,
		hideResults = function()
			resultGui.Enabled = false
		end,
		resultButton = function(): GuiObject
			return close
		end,
		onHeight = function(new: (number) -> ())
			listener = new
			tellHeight()
		end,
	}
end

return DisasterPanel
