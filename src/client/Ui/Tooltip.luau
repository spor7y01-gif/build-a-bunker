--!strict
-- A short explanation beside what the mouse rests on or a gamepad has selected. Touch screens have
-- neither, so nothing may be explained only here.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UiTheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UiTheme)
local Screen = require(script.Parent.Screen)
local Widgets = require(script.Parent.Widgets)

local WIDTH = 250
local GAP = 8

local Tooltip = {}

local gui: ScreenGui? = nil
local root: Frame
local label: TextLabel
local owner: GuiObject? = nil

local function create()
	local made, frame = Screen.new(Players.LocalPlayer:WaitForChild("PlayerGui"), "Tooltip", 20)
	root = frame
	label = Widgets.text(root, UiTheme.text.small)
	label.Name = "Text"
	label.BackgroundTransparency = 0
	label.BackgroundColor3 = Color3.fromHex(UiTheme.color.sunken)
	label.AutomaticSize = Enum.AutomaticSize.XY
	Widgets.maxSize(label, WIDTH)
	Widgets.rounded(label, UiTheme.corner.small)
	Widgets.padding(label, 10, 7)
	label.Visible = false
	gui = made
end

local function hide(object: GuiObject?)
	if object == nil or owner == object then
		owner = nil
		label.Visible = false
	end
end

local function place(object: GuiObject)
	local factor = Screen.factor()
	local corner = (object.AbsolutePosition - root.AbsolutePosition) / factor
	local size, own = object.AbsoluteSize / factor, label.AbsoluteSize / factor
	local room = Screen.size()
	local x = math.clamp(corner.X + size.X / 2 - own.X / 2, 4, math.max(4, room.X - own.X - 4))
	local above = corner.Y - own.Y - GAP
	label.Position = UDim2.fromOffset(x, if above >= 0 then above else corner.Y + size.Y + GAP)
end

local function show(object: GuiObject, text: string)
	if text == "" then
		return
	end
	label.Text = text
	label.Visible = true
	place(object)
	-- The size of new text is known a frame later.
	task.defer(function()
		if owner == object then
			place(object)
		end
	end)
end

function Tooltip.attach(object: GuiObject, text: string | () -> string)
	if not gui then
		create()
	end
	local function begin(input: Enum.PreferredInput)
		if UserInputService.PreferredInput ~= input then
			return
		end
		owner = object
		task.delay(UiTheme.seconds.tooltipDelay, function()
			-- The menu it belongs to may have closed since.
			local screen = object:FindFirstAncestorOfClass("ScreenGui")
			if owner == object and screen and screen.Enabled then
				show(object, if type(text) == "function" then text() else text)
			end
		end)
	end
	object.MouseEnter:Connect(function()
		begin(Enum.PreferredInput.KeyboardAndMouse)
	end)
	object.MouseLeave:Connect(function()
		hide(object)
	end)
	object.SelectionGained:Connect(function()
		begin(Enum.PreferredInput.Gamepad)
	end)
	object.SelectionLost:Connect(function()
		hide(object)
	end)
	if object:IsA("GuiButton") then
		object.Activated:Connect(function()
			hide(object)
		end)
	end
end

-- For when a menu closes under the pointer.
function Tooltip.clear()
	if gui then
		hide(nil)
	end
end

GuiService.MenuOpened:Connect(Tooltip.clear)

return Tooltip
