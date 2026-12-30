--!strict
-- What is on screen during play: cash, the backpack, buttons for the menu and building, and short
-- messages. The numbers are attributes that WalletService sets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local UiTheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UiTheme)
local PlayerState = require(script.Parent.Parent.PlayerState)
local Icons = require(script.Parent.Parent.Ui.Icons)
local Layers = require(script.Parent.Parent.Ui.Layers)
local Screen = require(script.Parent.Parent.Ui.Screen)
local Toasts = require(script.Parent.Parent.Ui.Toasts)
local Tooltip = require(script.Parent.Parent.Ui.Tooltip)
local Widgets = require(script.Parent.Parent.Ui.Widgets)
local NetworkController = require(script.Parent.NetworkController)

local SAVE_MESSAGE_SECONDS = 9
local BAR_HEIGHT = 40
local ICON_SIZE = 20
-- Below this width, in units, the bar has room for words only.
local ICONS_FROM = 520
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

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

local HudController = { Name = "HudController" }

local BELOW_BAR = 56
-- Beside the title of the menu, where a message covers nothing that is being read.
local IN_MENU = 12

local bar: Frame
local top = BELOW_BAR
local alert: TextButton
local boost: TextButton
local toasts: Toasts.Toasts
local saveWarning: TextButton
local backpackPressed: (() -> ())? = nil
local closeMenus: (() -> ())? = nil
local alertListeners: { (text: string?, colorHex: string) -> () } = {}

-- Shows a message near the top of the screen for a few seconds.
function HudController.say(text: string, kind: string, seconds: number?)
	toasts.say(text, if kind == "Bad" then "Bad" else "Good", seconds)
end

local function chip(order: number, name: string, icon: string?, colorHex: string): TextButton
	local button = Widgets.button(bar, "", colorHex)
	button.Name = name
	button.AutomaticSize = Enum.AutomaticSize.X
	button.Size = UDim2.fromOffset(0, BAR_HEIGHT)
	button.LayoutOrder = order
	local padding = Instance.new("UIPadding")
	padding.PaddingRight = UDim.new(0, 13)
	padding.Parent = button
	local picture = if icon then Icons.new(button, icon, ICON_SIZE, color.onBright) else nil
	local function arrange()
		local shows = picture ~= nil and Screen.size().X >= ICONS_FROM
		padding.PaddingLeft = UDim.new(0, if shows then ICON_SIZE + 17 else 13)
		if picture then
			picture.Visible = shows
			picture.AnchorPoint = Vector2.new(0, 0.5)
			picture.Position = UDim2.new(0, -ICON_SIZE - 7, 0.5, 0)
		end
	end
	Screen.Changed:Connect(arrange)
	arrange()
	return button
end

local function watchMoney(cash: TextButton, backpack: TextButton)
	local function refresh()
		cash.Text = `${PlayerState.commas(PlayerState.number("Cash"))}`
		local used, capacity =
			PlayerState.number("BackpackUsed"), PlayerState.number("BackpackCapacity")
		backpack.Text = `Bag {used}/{capacity}`
		backpack.BackgroundColor3 = Color3.fromHex(
			if used >= capacity and capacity > 0 then color.accent else color.neutral
		)
	end
	for _, name in { "Cash", "BackpackUsed", "BackpackCapacity" } do
		localPlayer:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
	backpack.Activated:Connect(function()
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
	local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
	playerGui.SelectionImageObject = Widgets.selectionFrame()
	local gui, root = Widgets.screen(playerGui, "Hud")

	-- At its normal width the chat reaches the bar on small windows.
	local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if chat then
		chat.WidthScale = 0.75
	end

	bar = Widgets.group(root, "Bar")
	-- Roblox keeps the chat in the top left corner and the player list in the top right.
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 8)
	bar.Size = UDim2.fromOffset(0, BAR_HEIGHT)
	bar.AutomaticSize = Enum.AutomaticSize.X
	Widgets.row(bar, 8)

	local cash = chip(1, "Cash", "Cash", color.heading)
	cash.Selectable = false
	cash.AutoButtonColor = false
	Tooltip.attach(cash, "Your cash. Sell what you dig to earn more.")
	local backpack = chip(2, "BackpackToggle", "Backpack", color.neutral)
	Tooltip.attach(backpack, "Rock and ore you carry. Press to see everything you have.")
	watchMoney(cash, backpack)
	alert = chip(9, "DisasterTime", nil, color.accent)
	alert.Selectable = false
	alert.AutoButtonColor = false
	alert.Visible = false

	boost = chip(8, "Boost", nil, color.info)
	boost.Selectable = false
	boost.AutoButtonColor = false
	boost.Visible = false

	toasts = Toasts.new(playerGui)

	-- After the messages exist, because it may speak at once.
	saveWarning = Widgets.fittedButton(root, "", color.bad)
	saveWarning.Name = "SaveWarning"
	saveWarning.Size = UDim2.fromOffset(0, BAR_HEIGHT)
	-- Below the bar, which has no room left on a narrow phone.
	saveWarning.AnchorPoint = Vector2.new(0.5, 0)
	saveWarning.Position = UDim2.new(0.5, 0, 0, BELOW_BAR)
	watchSaving(saveWarning)

	-- The title screen stands alone, and the menu shows cash and the backpack itself.
	local function cover()
		gui.Enabled = not Layers.isOpen("Title") and not Layers.isOpen("Menu")
		toasts.setTop(if Layers.isOpen("Menu") then IN_MENU else top + 4)
	end
	Layers.Changed:Connect(cover)
	cover()

	NetworkController.onNotice(function(kind: string, text: string)
		HudController.say(text, kind)
	end)
end

-- Moves messages below something that sits under the bar, such as the disaster warning.
function HudController.setTop(offset: number)
	top = offset
	if not Layers.isOpen("Menu") then
		toasts.setTop(offset + 4)
	end
	saveWarning.Position = UDim2.new(0.5, 0, 0, offset)
end

-- The time a disaster leaves, for while its warning is covered. Nil takes it away.
function HudController.setAlert(text: string?, colorHex: string)
	alert.Visible = text ~= nil
	alert.Text = text or ""
	alert.BackgroundColor3 = Color3.fromHex(colorHex)
	for _, listener in alertListeners do
		listener(text, colorHex)
	end
end

-- What is left of a boost, or nil. The shop shows it too, because a narrow phone has no room for it.
function HudController.setBoost(text: string?)
	boost.Visible = text ~= nil and Screen.size().X >= ICONS_FROM
	boost.Text = text or ""
end

-- For the screens that cover the bar.
function HudController.onAlert(listener: (text: string?, colorHex: string) -> ())
	table.insert(alertListeners, listener)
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
function HudController.addButton(
	name: string,
	label: string,
	icon: string,
	colorHex: string,
	tip: string
): TextButton
	local button = chip(3, name, icon, colorHex)
	button.Text = label
	Tooltip.attach(button, tip)
	return button
end

return HudController
