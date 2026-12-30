--!strict
-- Shows cash, the backpack and short messages. The numbers are attributes that WalletService sets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MaterialCatalog = require(Shared.Config.MaterialCatalog)
local WorldConfig = require(Shared.Config.WorldConfig)
local NetworkController = require(script.Parent.NetworkController)
local Widgets = require(script.Parent.Parent.Ui.Widgets)

local MESSAGE_SECONDS = 2.5

local palette = WorldConfig.palette
local localPlayer = Players.LocalPlayer

local HudController = { Name = "HudController" }

local message: TextLabel
local messageCount = 0
local backpackPanel: Frame

-- Shows one line near the top of the screen. A new line replaces the last one.
function HudController.say(text: string, kind: string)
	messageCount += 1
	local count = messageCount
	message.Text = text
	message.BackgroundColor3 =
		Color3.fromHex(if kind == "Bad" then "#8C2F2A" else palette.darkMetal)
	message.Visible = true
	task.delay(MESSAGE_SECONDS, function()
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

local function buildBackpack(gui: ScreenGui, toggle: TextButton)
	local panel = Widgets.panel(gui, "Backpack")
	backpackPanel = panel
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 58)
	panel.Size = UDim2.fromOffset(250, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.Visible = false
	Widgets.padding(panel, 10, 10)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = panel
	local empty = Widgets.text(panel, 15)
	empty.Size = UDim2.new(1, 0, 0, 30)
	empty.Text = "Empty. Dig something up."

	local function refresh()
		local used = localPlayer:GetAttribute("BackpackUsed") :: number? or 0
		local capacity = localPlayer:GetAttribute("BackpackCapacity") :: number? or 0
		toggle.Text = `Backpack {used}/{capacity}`
		toggle.BackgroundColor3 =
			Color3.fromHex(if used >= capacity then palette.hazard else palette.concrete)
		empty.Visible = used == 0
		for _, material in MaterialCatalog do
			local count = localPlayer:GetAttribute(`Material_{material.id}`) :: number? or 0
			local row: any = panel:FindFirstChild(material.id)
			if row then
				row.Visible = count > 0
				row.Count.Text = `{count} {material.displayName}`
			end
		end
	end

	for order, material in MaterialCatalog do
		local row = Instance.new("Frame")
		row.Name = material.id
		row.LayoutOrder = order
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 44)
		local swatch = Instance.new("Frame")
		swatch.AnchorPoint = Vector2.new(0, 0.5)
		swatch.Position = UDim2.fromScale(0, 0.5)
		swatch.Size = UDim2.fromOffset(18, 18)
		swatch.BackgroundColor3 = Color3.fromHex(material.colorHex)
		Widgets.rounded(swatch, 5)
		swatch.Parent = row
		local count = Widgets.text(row, 15)
		count.Name = "Count"
		count.Position = UDim2.fromOffset(26, 0)
		count.Size = UDim2.new(1, -100, 1, 0)
		local drop = Widgets.button(row, "Discard", palette.concrete)
		drop.AnchorPoint = Vector2.new(1, 0.5)
		drop.Position = UDim2.fromScale(1, 0.5)
		drop.Size = UDim2.fromOffset(78, 40)
		drop.TextSize = 14
		drop.Activated:Connect(function()
			NetworkController.send("DiscardMaterial", material.id)
		end)
		row.Parent = panel
	end

	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	localPlayer.AttributeChanged:Connect(refresh)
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
	buildBackpack(gui, backpack)

	message = Widgets.text(gui, 17)
	message.Name = "Message"
	message.AnchorPoint = Vector2.new(0.5, 0)
	message.Position = UDim2.new(0.5, 0, 0, 60)
	message.Size = UDim2.fromOffset(0, 38)
	message.AutomaticSize = Enum.AutomaticSize.X
	message.TextWrapped = false
	message.TextXAlignment = Enum.TextXAlignment.Center
	message.BackgroundTransparency = 0.1
	message.ZIndex = 5
	message.Visible = false
	Widgets.rounded(message, 10)
	Widgets.padding(message, 16, 0)

	NetworkController.onNotice(function(kind: string, text: string)
		HudController.say(text, kind)
	end)
end

-- Build mode uses the same part of the screen.
function HudController.closeBackpack()
	backpackPanel.Visible = false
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
