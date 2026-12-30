--!strict
-- The question another player asks, and the window for trading materials. Everything shown is what the
-- server says is on the table. Pressing Agree names the version that is on screen, so an offer that
-- changed a moment ago is never agreed to by accident.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MaterialCatalog = require(Shared.Config.MaterialCatalog)
local TradeConfig = require(Shared.Config.TradeConfig)
local UiTheme = require(Shared.Config.UiTheme)
local PlayerState = require(script.Parent.Parent.PlayerState)
local Layers = require(script.Parent.Parent.Ui.Layers)
local Widgets = require(script.Parent.Parent.Ui.Widgets)
local BuildController = require(script.Parent.BuildController)
local DeviceController = require(script.Parent.DeviceController)
local HudController = require(script.Parent.HudController)
local NetworkController = require(script.Parent.NetworkController)

type Offer = { [string]: number }
type State = {
	partnerUserId: number,
	partnerName: string,
	mine: Offer,
	theirs: Offer,
	iAgreed: boolean,
	theyAgreed: boolean,
	version: number,
	readyAt: number,
}
type Request = { id: string, kind: string, fromName: string, detail: string, seconds: number }
type Row = { frame: Frame, count: TextLabel, less: TextButton, more: TextButton, many: TextButton }

local WIDTH = 520
local STEP_MANY = 10
local ROW_HEIGHT = 48

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

local TradeController = { Name = "TradeController" }

local trade: State? = nil

local function offerText(offer: Offer): string
	local parts: { string } = {}
	for _, material in MaterialCatalog do
		local count = offer[material.id]
		if count then
			table.insert(parts, `{count} {material.displayName}`)
		end
	end
	return if #parts > 0 then table.concat(parts, ", ") else "Nothing yet"
end

local function buildRequests(playerGui: Instance)
	local gui, root = Widgets.screen(playerGui, "Request", 8)
	gui.Enabled = false
	local card = Widgets.panel(root, "Card", UiTheme.windowTransparency)
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.fromScale(0.5, 0.8)
	card.Size = UDim2.new(1, -24, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.maxSize(card, 360)
	Widgets.padding(card, 14, 12)
	Widgets.column(card, 8)
	local text = Widgets.line(card, 1, UiTheme.text.body, "Bold")
	text.Name = "Text"
	local time = Widgets.bar(card, 5)
	time.track.LayoutOrder = 2
	local buttons = Widgets.group(card, "Buttons")
	buttons.LayoutOrder = 3
	buttons.Size = UDim2.new(1, 0, 0, UiTheme.tapSize)
	Widgets.row(buttons, 8)
	local function button(name: string, order: number, colorHex: string): TextButton
		local made = Widgets.button(buttons, name, colorHex)
		made.Name = name
		made.LayoutOrder = order
		made.Size = UDim2.new(0.5, -4, 1, 0)
		return made
	end
	local yes = button("Yes", 1, color.positive)
	local no = button("No", 2, color.neutral)

	-- One question at a time. The others wait, and run out by themselves.
	local waiting: { { request: Request, endsAt: number } } = {}
	local function showNext()
		while waiting[1] and waiting[1].endsAt <= os.clock() do
			table.remove(waiting, 1)
		end
		local first = waiting[1]
		if not first then
			local selected = GuiService.SelectedObject
			if selected and selected:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
			gui.Enabled = false
			Layers.set("Request", false)
			return
		end
		local request = first.request
		text.Text = if request.kind == "Trade"
			then `{request.fromName} wants to trade with you`
			else `{request.fromName} offers you a blueprint of {request.detail}`
		gui.Enabled = not Layers.isOpen("Title") and not Layers.isOpen("Trade")
		Layers.set("Request", gui.Enabled)
		-- Saying no is where a gamepad starts, so that a press meant for the game agrees to nothing.
		if
			gui.Enabled
			and DeviceController.current() == "Gamepad"
			and not GuiService.SelectedObject
		then
			GuiService.SelectedObject = no
		end
	end
	local function answer(agreed: boolean)
		local first = table.remove(waiting, 1)
		if first then
			NetworkController.send("AnswerRequest", first.request.id, agreed)
		end
		showNext()
	end
	yes.Activated:Connect(function()
		answer(true)
	end)
	no.Activated:Connect(function()
		answer(false)
	end)
	NetworkController.listen("SocialRequest", function(request: Request)
		table.insert(waiting, { request = request, endsAt = os.clock() + request.seconds })
		showNext()
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local first = waiting[1]
			if first then
				time.set((first.endsAt - os.clock()) / first.request.seconds, color.accent)
				showNext()
			end
		end
	end)
end

local function buildWindow(playerGui: Instance)
	local gui, root = Widgets.screen(playerGui, "TradeWindow", 6)
	gui.Enabled = false
	local window = Widgets.panel(root, "Window", UiTheme.windowTransparency)
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.new(1, -16, 1, -12)
	Widgets.maxSize(window, WIDTH, 560)
	Widgets.padding(window, 14, 12)
	local stack = Widgets.column(window, 8)
	stack.VerticalFlex = Enum.UIFlexAlignment.None

	local title = Widgets.line(window, 1, UiTheme.text.title, "Bold")
	local get = Widgets.line(window, 2, UiTheme.text.body, "Bold", color.good)
	get.Name = "Get"
	local give = Widgets.line(window, 3, UiTheme.text.body, "Bold", color.heading)
	give.Name = "Give"
	local status = Widgets.line(window, 4, UiTheme.text.small, nil, color.muted)
	status.Name = "Status"
	local list = Widgets.scroll(window, "Materials", "Y")
	list.LayoutOrder = 5
	list.Size = UDim2.fromScale(1, 0)
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = list
	Widgets.column(list, 5)
	Widgets.padding(list, 3, 3)
	local footer = Widgets.group(window, "Footer")
	footer.LayoutOrder = 6
	footer.Size = UDim2.new(1, 0, 0, UiTheme.tapSize)
	Widgets.row(footer, 8)
	local agree = Widgets.button(footer, "Agree", color.positive)
	agree.Name = "Agree"
	agree.Size = UDim2.new(0.6, -4, 1, 0)
	local cancel = Widgets.button(footer, "Cancel trade", color.neutral)
	cancel.Name = "Cancel"
	cancel.LayoutOrder = 2
	cancel.Size = UDim2.new(0.4, -4, 1, 0)

	local function change(materialId: string, by: number)
		if trade then
			local count = (trade.mine[materialId] or 0) + by
			local most = math.min(TradeConfig.mostOfOne, PlayerState.carried(materialId))
			NetworkController.send("SetTradeOffer", materialId, math.clamp(count, 0, most))
		end
	end

	local rows: { [string]: Row } = {}
	for order, material in MaterialCatalog do
		local frame = Instance.new("Frame")
		frame.Name = material.id
		frame.LayoutOrder = order
		frame.BackgroundColor3 = Color3.fromHex(color.raised)
		frame.BorderSizePixel = 0
		frame.Size = UDim2.new(1, -8, 0, ROW_HEIGHT)
		Widgets.rounded(frame, UiTheme.corner.medium)
		Widgets.padding(frame, 8, 2)
		Widgets.row(frame, 6)
		local swatch = Instance.new("Frame")
		swatch.Size = UDim2.fromOffset(18, 18)
		swatch.BackgroundColor3 = Color3.fromHex(material.colorHex)
		Widgets.rounded(swatch, 5)
		swatch.Parent = frame
		local count = Widgets.text(frame, UiTheme.text.small, "Bold")
		count.Name = "Count"
		count.LayoutOrder = 2
		count.Size = UDim2.fromScale(0, 1)
		local fill = Instance.new("UIFlexItem")
		fill.FlexMode = Enum.UIFlexMode.Fill
		fill.Parent = count
		local function step(name: string, label: string, at: number, by: number): TextButton
			local button = Widgets.button(frame, label, color.neutral)
			button.Name = name
			button.LayoutOrder = at
			button.Size = UDim2.fromOffset(UiTheme.tapSize, UiTheme.tapSize)
			button.Activated:Connect(function()
				if button:GetAttribute("Enabled") then
					change(material.id, by)
				end
			end)
			return button
		end
		rows[material.id] = {
			frame = frame,
			count = count,
			less = step("Less", "-", 3, -1),
			more = step("More", "+", 4, 1),
			many = step("Many", `+{STEP_MANY}`, 5, STEP_MANY),
		}
		frame.Parent = list
	end
	local empty = Widgets.line(list, 1000, UiTheme.text.small, nil, color.muted)
	empty.Text = "You carry nothing to trade. You can still accept a gift."

	local function refresh()
		local now = trade
		if not now then
			return
		end
		title.Text = `Trade with {now.partnerName}`
		get.Text = `You get: {offerText(now.theirs)}`
		give.Text = `You give: {offerText(now.mine)}`
		local any = false
		for id, row in rows do
			local have, offered = PlayerState.carried(id), now.mine[id] or 0
			local shows = have > 0 or offered > 0
			any = any or shows
			row.frame.Visible = shows
			row.count.Text = ""
			for _, material in if shows then MaterialCatalog else {} do
				if material.id == id then
					row.count.Text = `{material.displayName} {offered}/{have}`
				end
			end
			local room = offered < math.min(have, TradeConfig.mostOfOne)
			Widgets.setEnabled(row.less, offered > 0, color.neutral)
			Widgets.setEnabled(row.more, room, color.neutral)
			Widgets.setEnabled(row.many, room, color.neutral)
		end
		empty.Visible = not any
		local settles = math.ceil(now.readyAt - Workspace:GetServerTimeNow())
		local isEmpty = next(now.mine) == nil and next(now.theirs) == nil
		local agreeText = if now.iAgreed
			then "You agreed"
			elseif settles > 0 and not isEmpty then `Agree ({settles})`
			else "Agree"
		agree.Text = agreeText
		Widgets.setEnabled(agree, not now.iAgreed and not isEmpty and settles <= 0, color.positive)
		status.Text = if now.theyAgreed
			then `{now.partnerName} agrees to this.`
			elseif now.iAgreed then `Waiting for {now.partnerName}.`
			elseif
				next(now.theirs) == nil and next(now.mine) ~= nil
			then "You get nothing back for this. Only agree if it is a gift."
			else "Any change means that both of you must agree again."
	end

	agree.Activated:Connect(function()
		if trade and agree:GetAttribute("Enabled") then
			NetworkController.send("AcceptTrade", trade.version)
		end
	end)
	cancel.Activated:Connect(function()
		NetworkController.send("CancelTrade")
	end)
	NetworkController.listen("TradeState", function(state: State?)
		local wasOpen = trade ~= nil
		trade = state
		gui.Enabled = state ~= nil
		Layers.set("Trade", state ~= nil)
		if state and not wasOpen then
			BuildController.stop()
			HudController.closeMenus()
			if DeviceController.current() == "Gamepad" then
				GuiService.SelectedObject = cancel
			end
		elseif not state then
			local selected = GuiService.SelectedObject
			if selected and selected:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
		end
		refresh()
	end)
	localPlayer.AttributeChanged:Connect(refresh)
	task.spawn(function()
		while true do
			task.wait(0.25)
			refresh()
		end
	end)
end

function TradeController.Start()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	buildRequests(playerGui)
	buildWindow(playerGui)
end

return TradeController
