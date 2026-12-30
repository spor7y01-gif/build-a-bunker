--!strict
-- Shows cash, the backpack and short messages. The numbers are attributes that WalletService sets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldConfig = require(Shared.Config.WorldConfig)
local NetworkController = require(script.Parent.NetworkController)
local Widgets = require(script.Parent.Parent.Ui.Widgets)

local MESSAGE_SECONDS = 2.5
local SAVE_MESSAGE_SECONDS = 9
-- By the SaveState attribute that SessionService sets.
local SAVE_WARNINGS: { [string]: { label: string, message: string } } = {
	Unsaved = {
		label = "Not saving",
		message = "Your save could not be loaded, so this visit is not saved. "
			.. "Your real bunker is safe. Rejoin in a few minutes to get it back.",
	},
	Retrying = {
		label = "Save delayed",
		message = "Your last save did not go through. We keep trying.",
	},
}

local palette = WorldConfig.palette
local localPlayer = Players.LocalPlayer

local HudController = { Name = "HudController" }

local message: TextLabel
local saveWarning: TextButton
local messageCount = 0
local backpackPressed: (() -> ())? = nil
local closeMenus: (() -> ())? = nil

-- Shows one line near the top of the screen. A new line replaces the last one.
function HudController.say(text: string, kind: string, seconds: number?)
	messageCount += 1
	local count = messageCount
	message.Text = text
	message.BackgroundColor3 =
		Color3.fromHex(if kind == "Bad" then "#8C2F2A" else palette.darkMetal)
	message.Visible = true
	task.delay(seconds or MESSAGE_SECONDS, function()
		if count == messageCount then
			message.Visible = false
		end
	end)
end

local function chip(parent: Instance, order: number, colorHex: string): TextButton
	local button = Widgets.button(parent, "", colorHex)
	button.AutomaticSize = Enum.AutomaticSize.X
	button.Size = UDim2.fromOffset(0, 40)
	button.LayoutOrder = order
	Widgets.padding(button, 14, 0)
	return button
end

local function watchBackpack(toggle: TextButton)
	local function refresh()
		local used = localPlayer:GetAttribute("BackpackUsed") :: number? or 0
		local capacity = localPlayer:GetAttribute("BackpackCapacity") :: number? or 0
		toggle.Text = `Bag {used}/{capacity}`
		toggle.BackgroundColor3 = Color3.fromHex(
			if used >= capacity and capacity > 0 then palette.hazard else palette.concrete
		)
	end
	localPlayer:GetAttributeChangedSignal("BackpackUsed"):Connect(refresh)
	localPlayer:GetAttributeChangedSignal("BackpackCapacity"):Connect(refresh)
	refresh()
	toggle.Activated:Connect(function()
		if backpackPressed then
			backpackPressed()
		end
	end)
end

-- Stays on screen while something is wrong with saving, and explains it when pressed.
local function watchSaving(warning: TextButton)
	local function explain()
		local state = localPlayer:GetAttribute("SaveState")
		if state then
			HudController.say(SAVE_WARNINGS[state :: string].message, "Bad", SAVE_MESSAGE_SECONDS)
		end
	end
	local function refresh()
		local state = localPlayer:GetAttribute("SaveState")
		warning.Visible = state ~= nil
		if state then
			warning.Text = SAVE_WARNINGS[state :: string].label
			explain()
		end
	end
	warning.Activated:Connect(explain)
	localPlayer:GetAttributeChangedSignal("SaveState"):Connect(refresh)
	refresh()
end

function HudController.Init()
	local gui = Widgets.screen(localPlayer:WaitForChild("PlayerGui"), "Hud")

	-- At its normal width the chat reaches the bar on small windows.
	local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if chat then
		chat.WidthScale = 0.75
	end

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.BackgroundTransparency = 1
	-- Roblox keeps the chat in the top left corner and the player list in the top right.
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 8)
	bar.Size = UDim2.fromOffset(0, 40)
	bar.AutomaticSize = Enum.AutomaticSize.X
	Widgets.row(bar, 8)
	bar.Parent = gui

	local cash = chip(bar, 1, palette.lamp)
	cash.Name = "Cash"
	cash.Selectable = false
	cash.AutoButtonColor = false
	local function showCash()
		cash.Text = `${localPlayer:GetAttribute("Cash") or 0}`
	end
	localPlayer:GetAttributeChangedSignal("Cash"):Connect(showCash)
	showCash()

	local backpack = chip(bar, 2, palette.concrete)
	backpack.Name = "BackpackToggle"
	watchBackpack(backpack)

	-- On its own screen, so that the menu does not cover the answer to a button pressed in it.
	local notices = Widgets.screen(gui.Parent :: Instance, "Notices")
	notices.DisplayOrder = 10
	message = Widgets.text(notices, 17)
	message.Name = "Message"
	message.AnchorPoint = Vector2.new(0.5, 0)
	message.Position = UDim2.new(0.5, 0, 0, 60)
	message.Size = UDim2.fromOffset(0, 38)
	message.TextXAlignment = Enum.TextXAlignment.Center
	message.BackgroundTransparency = 0.1
	message.Visible = false
	Widgets.rounded(message, 10)
	Widgets.padding(message, 16, 9)

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, math.huge)
	limit.Parent = message
	message.TextWrapped = true
	message.AutomaticSize = Enum.AutomaticSize.XY

	-- After the message label exists, because it may speak at once.
	saveWarning = chip(gui, 0, "#E4573D")
	saveWarning.Name = "SaveWarning"
	-- Below the bar, which has no room left on a narrow phone.
	saveWarning.AnchorPoint = Vector2.new(0.5, 0)
	saveWarning.Position = UDim2.new(0.5, 0, 0, 56)
	watchSaving(saveWarning)

	NetworkController.onNotice(function(kind: string, text: string)
		HudController.say(text, kind)
	end)
end

-- Moves messages below something that sits under the bar, such as the disaster warning.
function HudController.setTop(offset: number)
	message.Position = UDim2.new(0.5, 0, 0, offset + 4)
	saveWarning.Position = UDim2.new(0.5, 0, 0, offset)
end

-- MenuController owns the menu, and this lets the HUD and build mode reach it without knowing it.
function HudController.onBackpackPressed(run: () -> ())
	backpackPressed = run
end

function HudController.onCloseMenus(run: () -> ())
	closeMenus = run
end

function HudController.closeMenus()
	if closeMenus then
		closeMenus()
	end
end

-- Where other controllers add their buttons, beside cash and the backpack.
function HudController.addButton(name: string, label: string, colorHex: string): TextButton
	local bar = (localPlayer :: any).PlayerGui.Hud.Bar
	local button = chip(bar, 3, colorHex)
	button.Name = name
	button.Text = label
	return button
end

return HudController
