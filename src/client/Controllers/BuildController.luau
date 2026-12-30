--!strict
-- Build mode. The player picks a structure and places it, or points at one that is already there to
-- move, upgrade, paint or sell it. Every change is a request that the server may refuse.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildConfig = require(Shared.Config.BuildConfig)
local MaterialCatalog = require(Shared.Config.MaterialCatalog)
local MachineStatusCatalog = require(Shared.Config.MachineStatusCatalog)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local UiTheme = require(Shared.Config.UiTheme)
local BuildCost = require(Shared.Util.BuildCost)
local BunkerLayout = require(Shared.Util.BunkerLayout)
local BunkerSystems = require(Shared.Util.BunkerSystems)
local MachineFacts = require(Shared.Util.MachineFacts)
local PlotSpace = require(Shared.Util.PlotSpace)
local Tiers = require(Shared.Util.Tiers)
local Aim = require(script.Parent.Parent.Aim)
local BuildPanel = require(script.Parent.Parent.Ui.BuildPanel)
local Layers = require(script.Parent.Parent.Ui.Layers)
local BunkerMirror = require(script.Parent.Parent.BunkerMirror)
local HeldTool = require(script.Parent.Parent.HeldTool)
local PlacementPreview = require(script.Parent.Parent.PlacementPreview)
local DeviceController = require(script.Parent.DeviceController)
local HudController = require(script.Parent.HudController)
local NetworkController = require(script.Parent.NetworkController)

-- Where a structure would go right now, and why it cannot if it cannot.
type Spot = {
	plotId: number,
	x: number,
	y: number,
	z: number,
	rotation: number,
	problem: string?,
}

-- Above the default character and camera controls.
local INPUT_PRIORITY = 2000
-- Running wears machines slowly. Less than this is not worth mentioning.
local DAMAGED_BELOW = 0.9
local KEYS = {
	Toggle = { Enum.KeyCode.B, Enum.KeyCode.DPadUp },
	Confirm = { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 },
	Rotate = { Enum.KeyCode.R, Enum.KeyCode.ButtonR1 },
	Cancel = { Enum.KeyCode.Q, Enum.KeyCode.ButtonB },
	Undo = { Enum.KeyCode.Z, Enum.KeyCode.ButtonX },
	Menu = { Enum.KeyCode.Tab, Enum.KeyCode.ButtonY },
}

local localPlayer = Players.LocalPlayer

local BuildController = { Name = "BuildController" }

local panel: BuildPanel.BuildPanel
local buildInput: InputContext
local toggleButton: TextButton
local crosshair: Frame

local building = false
local pickedId: string? = nil -- A new structure to place.
local moving: Model? = nil -- A structure being moved.
local selected: Model? = nil -- A structure whose options are open.
local turns = 0 -- Quarter turns the player added.
local browsing = true -- On touch screens the catalog is put away to aim at what is built.
local spot: Spot? = nil

local function isTouch(): boolean
	return DeviceController.current() == "Touch"
end

local function aimFromMiddle(): boolean
	return DeviceController.current() ~= "KeyboardAndMouse"
end

local function mayBuild(plotId: number): boolean
	local state = (ReplicatedStorage :: any).PlotStates:FindFirstChild(tostring(plotId))
	return state ~= nil
		and (
			state:GetAttribute("OwnerUserId") == localPlayer.UserId
			or state:GetAttribute(`Builder_{localPlayer.UserId}`) == true
		)
end

local function structureIdOf(model: Model): string
	return model:GetAttribute("StructureId") :: string
end

local function shortfall(cost: BuildCost.Cost): string?
	local cash = localPlayer:GetAttribute("Cash") :: number? or 0
	if cash < cost.cash then
		return `needs ${cost.cash - cash} more`
	end
	for _, material in MaterialCatalog do
		local have = localPlayer:GetAttribute(`Material_{material.id}`) :: number? or 0
		local missing = (cost.materials[material.id] or 0) - have
		if missing > 0 then
			return `needs {missing} more {material.displayName}`
		end
	end
	return nil
end

-- The spot under the pointer for the structure in hand.
local function findSpot(structureId: string, movingId: number?): Spot?
	local structure = BunkerLayout.structure(structureId)
	local character = localPlayer.Character
	local target = Aim.cast(aimFromMiddle())
	if not structure or not character or not target or not target.openCell then
		return nil
	end
	local mirror = BunkerMirror.get(target.plotId)
	if not mirror then
		return nil
	end

	-- A panel or lamp puts its back on the side being pointed at. Anything else faces the player.
	local rotation: number
	local onSide = structure.slot == "Wall" or structure.slot == "Mount"
	if onSide and math.abs(target.normal.Y) < 0.5 then
		rotation = Aim.rotationToward(-target.normal.X, -target.normal.Z)
	else
		local look = target.origin:VectorToObjectSpace(workspace.CurrentCamera.CFrame.LookVector)
		rotation = Aim.rotationToward(look.X, look.Z)
	end
	rotation = (rotation + turns) % 4

	-- A large structure may cover the pointed cell with any of its cells, so take the first that fits.
	local cell = target.openCell
	local width, _, depth = BunkerLayout.footprint(structure, rotation)
	local x, z = cell.X, cell.Z
	local problem = mirror.layout.placeError(structureId, x, cell.Y, z, rotation, movingId)
	for dx = 0, width - 1 do
		for dz = 0, depth - 1 do
			local tryX, tryZ = cell.X - dx, cell.Z - dz
			if
				problem
				and not mirror.layout.placeError(
					structureId,
					tryX,
					cell.Y,
					tryZ,
					rotation,
					movingId
				)
			then
				x, z, problem = tryX, tryZ, nil
			end
		end
	end

	local frame = PlotSpace.structureFrame(target.plotId, structureId, x, cell.Y, z, rotation)
	local distance = (character:GetPivot().Position - frame.Position).Magnitude
	if not mayBuild(target.plotId) then
		problem = "only the owner can let you build here"
	elseif distance > BuildConfig.buildReachStuds then
		problem = "it is too far away"
	elseif not movingId and not mirror.isUnlocked(structureId) then
		problem = BunkerLayout.lockText(structure)
	elseif not movingId then
		problem = problem or shortfall(BuildCost.place(structure))
	end
	return {
		plotId = target.plotId,
		x = x,
		y = cell.Y,
		z = z,
		rotation = rotation,
		problem = problem,
	}
end

-- The structure being pointed at. A lamp does not stop rays, so it is found by its size instead.
local function findStructure(): Model?
	local target = Aim.cast(aimFromMiddle())
	if not target or not mayBuild(target.plotId) then
		return nil
	end
	local mirror = BunkerMirror.get(target.plotId)
	local structures = if mirror then mirror.contents:FindFirstChild("Structures") else nil
	if not structures then
		return nil
	end
	for _, child in structures:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("Cell") == target.openCell then
			local structure = BunkerLayout.structure(structureIdOf(child))
			if structure and structure.slot == "Mount" then
				local box, extents = child:GetBoundingBox()
				local offset = box:PointToObjectSpace(target.position):Abs() - extents / 2
				if math.max(offset.X, offset.Y, offset.Z) < 1 then
					return child
				end
			end
		end
	end
	return target.structure
end

local function describe(model: Model): BuildPanel.Selection?
	local structure = BunkerLayout.structure(structureIdOf(model))
	if not structure then
		return nil
	end
	local tier = model:GetAttribute("Tier") :: number
	local entry = Tiers.get(structure, tier)
	local nextEntry = Tiers.get(structure, tier + 1)
	local durability = BunkerLayout.durability(structure.id, tier)
	local condition = model:GetAttribute("Condition") :: number?
	local upgrade = BuildCost.upgrade(structure, tier)
	local refund = BuildCost.refund(structure, tier)
	local status = MachineStatusCatalog.byId[model:GetAttribute("Status") :: any]
	local facts = MachineFacts.summary(structure, tier)
	local detail: string
	if status and status.level ~= "Fine" then
		detail = `{status.label}. {status.advice}`
	elseif condition and condition < DAMAGED_BELOW then
		detail =
			`Damaged: {math.floor(durability * condition)} of {math.round(durability)} durability left.`
	elseif facts ~= "" then
		detail = `{if status then `{status.label}. ` else ""}{facts}.`
	else
		detail = `{structure.description} Durability {math.round(durability)}.`
	end
	return {
		title = if not entry
			then structure.displayName
			elseif structure.hasMarks then `{structure.displayName} {entry.displayName}`
			else `{entry.displayName} {structure.displayName}`,
		detail = detail,
		upgradeLabel = if upgrade
			then `{if nextEntry then nextEntry.displayName else "Upgrade"} {BuildPanel.priceText(
				upgrade.cash,
				upgrade.materials
			)}`
			else nil,
		sellLabel = `Sell +{BuildPanel.priceText(refund.cash, refund.materials)}`,
		canPaint = structure.paintSlot ~= nil,
	}
end

local outline: Highlight

local function hasExtraPaints(): boolean
	for _, offer in MonetizationConfig.offers do
		if
			offer.grants
			and offer.grants.paints
			and localPlayer:GetAttribute(`Pass_{offer.key}`) == true
		then
			return true
		end
	end
	return false
end

local function refreshPanel()
	panel.setExtraPaints(hasExtraPaints())
	local touch = isTouch()
	local placing = pickedId ~= nil or moving ~= nil
	panel.setPage(if selected then describe(selected) else nil, touch, placing or not browsing)
	panel.setPicked(pickedId)
	if not touch or selected or (browsing and not placing) then
		panel.setTouchButtons({})
	elseif placing then
		panel.setTouchButtons({ "Confirm", "Rotate", "Cancel" })
	else
		panel.setTouchButtons({ "Select", "Browse" })
	end
	crosshair.Visible = building
		and not selected
		and aimFromMiddle()
		and not (touch and browsing and not placing)
end

local selectedChanged: RBXScriptConnection? = nil

local function openOptions(model: Model?)
	if selectedChanged then
		selectedChanged:Disconnect()
		selectedChanged = nil
	end
	selected = model
	if model then
		selectedChanged = model.AttributeChanged:Connect(refreshPanel)
	end
	refreshPanel()
	if DeviceController.current() == "Gamepad" then
		GuiService.SelectedObject = if model then panel.firstButton() else nil
	end
end

local function hold(structureId: string?, model: Model?)
	pickedId = structureId
	moving = model
	turns = 0
	spot = nil
	PlacementPreview.hide()
	GuiService.SelectedObject = nil
	openOptions(nil)
end

local function keyName(action: string): string
	local gamepad = DeviceController.current() == "Gamepad"
	local key = KEYS[action][if gamepad then 2 else 1]
	if key == Enum.KeyCode.MouseLeftButton then
		return "Click"
	end
	local name = UserInputService:GetStringForKeyCode(key)
	-- Gamepad buttons have no text of their own, and ButtonY reads better as Y.
	return if name ~= "" then name else (string.gsub(key.Name, "^Button", ""))
end

-- Whether a machine would stand out of reach of everything that carries power. It may still be built.
local function lacksPower(structureId: string, at: Spot): boolean
	local structure = BunkerLayout.structure(structureId)
	local mirror = BunkerMirror.get(at.plotId)
	if not structure or not mirror or structure.power >= 0 then
		return false
	end
	return not BunkerSystems.isNearPower(mirror.layout.all(), at.x, at.y, at.z)
end

local function render()
	if not building then
		return
	end
	if selected and not selected.Parent then
		openOptions(nil)
	end
	if moving and not moving.Parent then
		hold(nil, nil)
	end

	local structureId = pickedId or (if moving then structureIdOf(moving) else nil)
	if structureId then
		local movingId = if moving then moving:GetAttribute("PlacementId") :: number else nil
		local movingPlot = if moving then moving:GetAttribute("PlotId") else nil
		spot = findSpot(structureId, movingId)
		outline.Adornee = moving
		if spot and movingPlot and movingPlot ~= spot.plotId then
			spot = nil
		end
		if not spot then
			PlacementPreview.hide()
			local picked = BunkerLayout.structure(structureId)
			local facts = if picked then MachineFacts.summary(picked, 1) else ""
			panel.setHint(
				if picked
					then `{picked.displayName}: {if facts ~= "" then facts else picked.description}`
					else "Point at a dug-out space in your bunker",
				false
			)
			return
		end
		PlacementPreview.show(
			structureId,
			PlotSpace.structureFrame(
				spot.plotId,
				structureId,
				spot.x,
				spot.y,
				spot.z,
				spot.rotation
			),
			spot.problem == nil
		)
		if spot.problem then
			panel.setHint(`Can't place: {spot.problem}`, true)
		elseif lacksPower(structureId, spot) then
			panel.setHint("Fits, but too far from power. Build a Junction Box between", true)
		elseif isTouch() then
			panel.setHint("Fits here", false)
		else
			panel.setHint(
				`[{keyName("Confirm")}] Place   [{keyName("Rotate")}] Turn   [{keyName("Cancel")}] Stop`,
				false
			)
		end
		return
	end

	if selected then
		outline.Adornee = selected
		panel.setHint("", false)
		return
	end
	local covered = isTouch() and browsing
	local pointed = if covered then nil else findStructure()
	outline.Adornee = pointed
	local name = if pointed then BunkerLayout.structure(structureIdOf(pointed)) else nil
	if name then
		panel.setHint(
			if isTouch() then name.displayName else `[{keyName("Confirm")}] {name.displayName}`,
			false
		)
	elseif isTouch() then
		panel.setHint(
			if browsing then "Pick something to build" else "Aim at something you built",
			false
		)
	elseif DeviceController.current() == "Gamepad" then
		panel.setHint(`[{keyName("Menu")}] Pick something to build`, false)
	else
		panel.setHint("Pick something to build, or select something you built", false)
	end
	local character = localPlayer.Character
	local plotId = if character then PlotSpace.locate(character:GetPivot().Position) else nil
	local mirror = if plotId then BunkerMirror.get(plotId) else nil
	if mirror then
		panel.setLocks(mirror.isUnlocked)
	end
	panel.setAffordable(function(id: string): boolean
		local entry = BunkerLayout.structure(id)
		return entry ~= nil and shortfall(BuildCost.place(entry)) == nil
	end)
end

local function confirm()
	if not pickedId and not moving then
		openOptions(findStructure())
		return
	end
	local place = spot
	if not place then
		return
	end
	if place.problem then
		HudController.say(`Can't place: {place.problem}`, "Bad")
		return
	end
	if moving then
		NetworkController.send(
			"MoveStructure",
			place.plotId,
			moving:GetAttribute("PlacementId"),
			place.x,
			place.y,
			place.z,
			place.rotation
		)
		hold(nil, nil)
	else
		NetworkController.send(
			"PlaceStructure",
			pickedId,
			place.plotId,
			place.x,
			place.y,
			place.z,
			place.rotation
		)
	end
end

local function setBuilding(on: boolean)
	if on == building then
		return
	end
	building = on
	Layers.set("Build", on)
	browsing = true
	buildInput.Enabled = on
	panel.setVisible(on)
	if on then
		HudController.closeMenus()
	end
	hold(nil, nil)
	outline.Adornee = nil
	toggleButton.Text = if on then "Done" else "Build"
	-- Doors use the same gamepad button as undo.
	ProximityPromptService.Enabled = not on
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, not on)

	-- The tool goes away while building, so that a click cannot also dig.
	local character = localPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid and humanoid.Health > 0 then
		if on then
			humanoid:UnequipTools()
		else
			local tool = HeldTool.digging()
			if tool then
				humanoid:EquipTool(tool)
			end
		end
	end
end

-- For other menus that need the screen.
function BuildController.stop()
	setBuilding(false)
end

-- Runs one of the named actions. Keys, gamepad buttons and on-screen buttons all end up here.
local function act(name: string)
	if name == "Toggle" then
		if not Layers.isOpen("Title") then
			setBuilding(not building)
		end
	elseif name == "Exit" then
		setBuilding(false)
	elseif not building then
		return
	elseif name == "Confirm" then
		confirm()
	elseif name == "Rotate" then
		turns += 1
	elseif name == "Cancel" then
		if GuiService.SelectedObject and not selected then
			GuiService.SelectedObject = nil
		elseif pickedId or moving or selected then
			hold(nil, nil)
		else
			setBuilding(false)
		end
	elseif name == "Browse" then
		browsing = not browsing
		refreshPanel()
	elseif name == "Deselect" then
		hold(nil, nil)
	elseif name == "Undo" then
		NetworkController.send("UndoBuild")
	elseif name == "Menu" then
		GuiService.SelectedObject = if GuiService.SelectedObject then nil else panel.firstButton()
	elseif selected then
		local plotId = selected:GetAttribute("PlotId")
		local placementId = selected:GetAttribute("PlacementId")
		if name == "Move" then
			hold(nil, selected)
		elseif name == "Upgrade" then
			NetworkController.send("UpgradeStructure", plotId, placementId)
		elseif name == "Sell" then
			NetworkController.send("SellStructure", plotId, placementId)
		end
	end
end

local function newContext(name: string, priority: number): InputContext
	local context = Instance.new("InputContext")
	context.Name = name
	context.Priority = priority
	context.Parent = ReplicatedStorage
	return context
end

local function bind(context: InputContext, name: string)
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, key in KEYS[name] do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	action.Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() then
			return
		end
		-- A press on a menu belongs to the menu.
		if name == "Confirm" then
			if GuiService.SelectedObject then
				return
			end
			if DeviceController.current() == "KeyboardAndMouse" and Aim.overMenu() then
				return
			end
		end
		act(name)
	end)
end

function BuildController.Start()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	panel = BuildPanel.new(playerGui, {
		pick = function(structureId: string)
			hold(if pickedId == structureId then nil else structureId, nil)
		end,
		action = act,
		paint = function(code: number)
			if selected then
				NetworkController.send(
					"PaintStructure",
					selected:GetAttribute("PlotId"),
					selected:GetAttribute("PlacementId"),
					code
				)
			end
		end,
	})

	outline = Instance.new("Highlight")
	outline.Name = "BuildSelection"
	outline.FillTransparency = 0.8
	outline.FillColor = Color3.fromHex(UiTheme.color.accent)
	outline.OutlineColor = outline.FillColor
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = playerGui

	local hud = playerGui:WaitForChild("Hud")
	crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	-- Aim uses the middle of the whole screen, and this screen starts below the top bar.
	crosshair.Position = UDim2.new(0.5, 0, 0.5, -GuiService:GetGuiInset().Y / 2)
	crosshair.Size = UDim2.fromOffset(8, 8)
	crosshair.BackgroundColor3 = Color3.new(1, 1, 1)
	crosshair.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = crosshair
	crosshair.Parent = hud

	toggleButton = HudController.addButton(
		"BuildToggle",
		"Build",
		"Build",
		UiTheme.color.positive,
		"Place, move, upgrade and sell what is in your bunker"
	)
	toggleButton.Activated:Connect(function()
		act("Toggle")
	end)

	bind(newContext("GameInput", INPUT_PRIORITY), "Toggle")
	buildInput = newContext("BuildInput", INPUT_PRIORITY + 1)
	buildInput.Enabled = false
	-- Keeps the build keys from reaching the camera and the player list while building.
	buildInput.Sink = true
	for _, name in { "Confirm", "Rotate", "Cancel", "Undo", "Menu" } do
		bind(buildInput, name)
	end

	DeviceController.Changed:Connect(refreshPanel)
	localPlayer.CharacterAdded:Connect(function()
		setBuilding(false)
	end)
	RunService.PreRender:Connect(render)
end

return BuildController
