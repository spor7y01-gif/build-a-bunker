--!strict
-- Digging from the player's side: outlines the cell they would dig and asks the server for swings
-- while they use their tool. ToolAnimationController moves the arms.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildConfig = require(Shared.Config.BuildConfig)
local GameConfig = require(Shared.Config.GameConfig)
local ToolCatalog = require(Shared.Config.ToolCatalog)
local WorldConfig = require(Shared.Config.WorldConfig)
local Grid = require(Shared.Util.Grid)
local PlotSpace = require(Shared.Util.PlotSpace)
local Aim = require(script.Parent.Parent.Aim)
local Boosts = require(script.Parent.Parent.Boosts)
local BunkerMirror = require(script.Parent.Parent.BunkerMirror)
local HeldTool = require(script.Parent.Parent.HeldTool)
local DeviceController = require(script.Parent.DeviceController)
local NetworkController = require(script.Parent.NetworkController)
local Layers = require(script.Parent.Parent.Ui.Layers)
local Widgets = require(script.Parent.Parent.Ui.Widgets)

local EQUIP_WAIT_SECONDS = 30

type DigTarget = { plotId: number, cell: Vector3, problem: string?, damage: number }

local palette = WorldConfig.palette
local localPlayer = Players.LocalPlayer

local DigController = { Name = "DigController" }

local using = false
local buttonHeld = false
local swinging = false

local outline: Part
local box: SelectionBox
local bar: BillboardGui
local fill: Frame
local label: TextLabel
local digButton: TextButton

local function heldTool(): (Tool?, ToolCatalog.Tool?)
	return HeldTool.get("Dig")
end

-- The rock straight ahead of the character, for when the middle of the screen misses.
local function ahead(character: Model): (number?, Vector3?)
	local pivot = character:GetPivot()
	local plotId, cell = PlotSpace.locate(pivot.Position)
	if not plotId or not cell then
		return nil, nil
	end
	local look = PlotSpace.origin(plotId):VectorToObjectSpace(pivot.LookVector)
	local step = if math.abs(look.X) > math.abs(look.Z)
		then Vector3.new(math.sign(look.X), 0, 0)
		else Vector3.new(0, 0, math.sign(look.Z))
	local nextCell = cell + step
	if not Grid.contains(GameConfig.plotCells, nextCell.X, nextCell.Y, nextCell.Z) then
		return nil, nil
	end
	return plotId, nextCell
end

local function inReach(plotId: number, cell: Vector3, position: Vector3): boolean
	return PlotSpace.distanceToCell(plotId, cell.X, cell.Y, cell.Z, position)
		<= BuildConfig.digReachStuds
end

-- What the player would hit at a cell, or nil when there is nothing to dig within reach.
local function check(plotId: number, cell: Vector3, position: Vector3): DigTarget?
	if not inReach(plotId, cell, position) then
		return nil
	end
	local mirror = BunkerMirror.get(plotId)
	if not mirror then
		return nil
	end
	local problem = mirror.digError(cell.X, cell.Y, cell.Z)
	if problem == "already dug" then
		return nil
	end
	local state = (ReplicatedStorage :: any).PlotStates:FindFirstChild(tostring(plotId))
	local userId = localPlayer.UserId
	if
		state:GetAttribute("OwnerUserId") ~= userId
		and state:GetAttribute(`Builder_{userId}`) ~= true
	then
		problem = "only the owner can let you dig here"
	end
	return {
		plotId = plotId,
		cell = cell,
		problem = problem,
		damage = mirror.damage(cell.X, cell.Y, cell.Z),
	}
end

local function findTarget(): DigTarget?
	local character = localPlayer.Character
	if not character then
		return nil
	end
	local position = character:GetPivot().Position
	local device = DeviceController.current()
	local fromMiddle = device == "Gamepad" or (device == "Touch" and (buttonHeld or not using))

	local aimed = Aim.cast(fromMiddle)
	local plotId: number? = if aimed then aimed.plotId else nil
	local cell: Vector3? = if aimed then aimed.solidCell else nil
	if fromMiddle and (not plotId or not cell or not inReach(plotId, cell, position)) then
		plotId, cell = ahead(character)
	end
	if not plotId or not cell then
		return nil
	end
	return check(plotId, cell :: Vector3, position)
end

local function render()
	local tool = heldTool()
	digButton.Visible = tool ~= nil
		and DeviceController.current() == "Touch"
		and not Layers.isOpen("Title")
		and not Layers.isOpen("Menu")
	local target = if tool then findTarget() else nil
	box.Visible = target ~= nil
	bar.Enabled = target ~= nil and (target.damage > 0 or target.problem ~= nil)
	if not target then
		return
	end
	local cell = target.cell
	outline.CFrame = PlotSpace.cellFrame(target.plotId, cell.X, cell.Y, cell.Z)
	box.Color3 = Color3.fromHex(if target.problem then palette.rock else palette.hazard)
	fill.Size = UDim2.fromScale(target.damage, 1);
	(fill.Parent :: Frame).Visible = target.problem == nil
	label.Visible = target.problem ~= nil
	label.Text = target.problem or ""
end

-- Swings at the tool's own speed until the player lets go. The server holds the same clock.
local function swing()
	if swinging then
		return
	end
	swinging = true
	repeat
		local _, entry = heldTool()
		if not entry then
			break
		end
		local target = findTarget()
		if target and not target.problem then
			local cell = target.cell
			NetworkController.send("Dig", target.plotId, cell.X, cell.Y, cell.Z)
		end
		task.wait(entry.cooldownSeconds / Boosts.digSpeed(localPlayer))
	until not using
	swinging = false
end

local function isBuilding(): boolean
	return Layers.isOpen("Build")
end

-- Takes the digging tool in hand when the character spawns and when the player picks another one, so
-- that digging needs no extra step.
local function equipDiggingTool()
	local character = localPlayer.Character
	local deadline = os.clock() + EQUIP_WAIT_SECONDS
	while character and localPlayer.Character == character and os.clock() < deadline do
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local tool = HeldTool.digging()
		if tool and tool.Parent == character then
			return
		end
		if humanoid and tool and tool:FindFirstChild("Handle") then
			-- Build mode puts tools away, and takes out the right one when it ends.
			if not isBuilding() then
				humanoid:EquipTool(tool)
			end
			return
		end
		task.wait(0.1)
	end
end

local function watchCharacter(character: Model)
	local function watch(child: Instance)
		if child:IsA("Tool") and not child:GetAttribute("DigWatched") then
			child:SetAttribute("DigWatched", true)
			child.Activated:Connect(function()
				using = true
				swing()
			end)
			child.Deactivated:Connect(function()
				using = false
			end)
			child.Unequipped:Connect(function()
				using = false
			end)
		end
	end
	character.ChildAdded:Connect(watch)
	for _, child in character:GetChildren() do
		watch(child)
	end
	task.spawn(equipDiggingTool)
end

local function buildMarker()
	local folder = Instance.new("Folder")
	folder.Name = "DigMarker"
	outline = Instance.new("Part")
	outline.Name = "Outline"
	outline.Anchored = true
	outline.CanCollide = false
	outline.CanQuery = false
	outline.CanTouch = false
	outline.Transparency = 1
	outline.Size = Vector3.one * (GameConfig.cellSizeStuds + 0.05)
	outline.Parent = folder
	box = Instance.new("SelectionBox")
	box.Adornee = outline
	box.LineThickness = 0.06
	box.Visible = false
	box.Parent = outline
	folder.Parent = Workspace

	bar = Instance.new("BillboardGui")
	bar.Name = "DigProgress"
	bar.Adornee = outline
	bar.AlwaysOnTop = true
	bar.Size = UDim2.fromOffset(220, 34)
	bar.Enabled = false
	-- Otherwise Roblox destroys it when the player respawns.
	bar.ResetOnSpawn = false
	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0.5, 0.5)
	track.Position = UDim2.fromScale(0.5, 0.5)
	track.Size = UDim2.fromOffset(90, 12)
	track.BackgroundColor3 = Color3.fromHex(palette.bedrock)
	Widgets.rounded(track, 6)
	track.Parent = bar
	fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.fromHex(palette.hazard)
	Widgets.rounded(fill, 6)
	fill.Parent = track
	label = Widgets.text(bar, 15)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextStrokeTransparency = 0.4
	bar.Parent = localPlayer:WaitForChild("PlayerGui")
end

local function buildDigButton()
	local _, root = Widgets.screen(localPlayer:WaitForChild("PlayerGui"), "DigTouch")
	digButton = Widgets.button(root, "Dig", palette.hazard)
	digButton.Name = "Dig"
	digButton.AnchorPoint = Vector2.new(1, 1)
	-- Beside Roblox's jump button.
	digButton.Position = UDim2.new(1, -140, 1, -28)
	digButton.Size = UDim2.fromOffset(84, 84)
	digButton.TextSize = 22
	digButton.Visible = false
	Widgets.rounded(digButton, 42)

	digButton.MouseButton1Down:Connect(function()
		local tool = heldTool()
		if tool then
			buttonHeld = true
			tool:Activate()
		end
	end)
	-- The finger may slide off the button, so letting go anywhere counts.
	game:GetService("UserInputService").InputEnded:Connect(function(input: InputObject)
		if
			buttonHeld
			and (
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			)
		then
			buttonHeld = false
			local tool = heldTool()
			if tool then
				tool:Deactivate()
			end
		end
	end)
end

function DigController.Start()
	buildMarker()
	buildDigButton()
	localPlayer.CharacterAdded:Connect(watchCharacter)
	if localPlayer.Character then
		watchCharacter(localPlayer.Character)
	end
	localPlayer:GetAttributeChangedSignal("EquippedTool"):Connect(equipDiggingTool)
	-- A new skin replaces the tool.
	localPlayer:GetAttributeChangedSignal("Look_ToolSkin"):Connect(equipDiggingTool)
	RunService.PreRender:Connect(render)
end

return DigController
