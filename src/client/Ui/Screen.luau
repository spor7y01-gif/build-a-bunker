--!strict
-- Every screen of the interface starts here. It gives a ScreenGui with a root frame that is scaled to the
-- device and to the player's choice of size, and that stays inside the safe area. Everything in the root
-- is laid out in units, which InterfaceScale explains. Never compare units with AbsoluteSize: divide by
-- Screen.factor() first.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local InterfaceScale = require(ReplicatedStorage:WaitForChild("Shared").Util.InterfaceScale)
local Preferences = require(script.Parent.Parent.Preferences)

local Screen = {}

local changed = Instance.new("BindableEvent")
Screen.Changed = changed.Event

type Root = { frame: Frame, scale: UIScale }
local roots: { Root } = {}
local factor = 1
local size = Vector2.new(1, 1)
local started = false

local function apply(root: Root)
	local margin = InterfaceScale.margin(GuiService:IsTenFootInterface())
	local share = (1 - 2 * margin) / factor
	root.scale.Scale = factor
	root.frame.Position = UDim2.fromScale(margin, margin)
	root.frame.Size = UDim2.fromScale(share, share)
end

local function update()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local topLeft, bottomRight = GuiService:GetGuiInset()
	local pixels = camera.ViewportSize - topLeft - bottomRight
	local tenFoot = GuiService:IsTenFootInterface()
	factor = InterfaceScale.factor(pixels.X, pixels.Y, tenFoot, Preferences.number("TextSize"))
	size = pixels * (1 - 2 * InterfaceScale.margin(tenFoot)) / factor
	for _, root in roots do
		apply(root)
	end
	changed:Fire()
end

local function start()
	started = true
	local connection: RBXScriptConnection? = nil
	local function watchCamera()
		if connection then
			connection:Disconnect()
		end
		local camera = Workspace.CurrentCamera
		if camera then
			connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		end
		update()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()
	Preferences.follow("TextSize", update)
end

function Screen.new(parent: Instance, name: string, displayOrder: number?): (ScreenGui, Frame)
	if not started then
		start()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = displayOrder or 0
	local frame = Instance.new("Frame")
	frame.Name = "Root"
	frame.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local root = { frame = frame, scale = scale }
	apply(root)
	table.insert(roots, root)
	frame.Parent = gui
	gui.Parent = parent
	return gui, frame
end

-- Real pixels in one unit.
function Screen.factor(): number
	return factor
end

-- The room there is, in units.
function Screen.size(): Vector2
	return size
end

-- Whether to stack what would stand side by side on a larger screen.
function Screen.isCompact(): boolean
	return InterfaceScale.isCompact(size.X)
end

return Screen
