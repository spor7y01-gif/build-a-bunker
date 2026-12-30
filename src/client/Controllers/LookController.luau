--!strict
-- Draws what players wear and bring along: name tags, hats and robots. Each client makes its own copies
-- from the Look_ attributes that LookService sets on every player, so they cost the server nothing and
-- cannot get in anyone's way.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LookCatalog = require(Shared.Config.LookCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local AssetLibrary = require(Shared.Util.AssetLibrary)
local Preferences = require(script.Parent.Parent.Preferences)
local Widgets = require(script.Parent.Parent.Ui.Widgets)

local CHECK_SECONDS = 0.5
local TAG_DISTANCE = 60
local ROBOT_DISTANCE = 150
-- Where the robot floats, seen from the character: right, up and behind.
local ROBOT_OFFSET = Vector3.new(3.2, 0.6, 2.4)
local ROBOT_CATCH_UP = 5 -- Higher follows more tightly.
local ROBOT_JUMPS_BEYOND = 40

type Worn = { character: Model, id: string, object: Instance }

local LookController = { Name = "LookController" }

local worn: { [Player]: { [string]: Worn } } = {}
local robots: { [Player]: { model: Model, at: CFrame? } } = {}

local function lookOf(player: Player, kind: LookCatalog.Kind): LookCatalog.Look?
	local id = player:GetAttribute(`Look_{kind}`)
	for _, look in LookCatalog do
		if look.id == id and look.kind == kind then
			return look
		end
	end
	return nil
end

local function makeTag(head: BasePart, look: LookCatalog.Look): Instance
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Size = UDim2.fromOffset(100, 22)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.1, 0)
	gui.MaxDistance = TAG_DISTANCE
	gui.Adornee = head
	local label = Widgets.text(gui, UiTheme.text.small, "Bold")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.TextWrapped = false
	label.Text = look.text or ""
	label.TextColor3 = Color3.fromHex(UiTheme.color.onBright)
	label.BackgroundColor3 = Color3.fromHex(look.colorHex or UiTheme.color.heading)
	label.BackgroundTransparency = 0
	Widgets.rounded(label, UiTheme.corner.small)
	Widgets.padding(label, 8, 0)
	gui.Parent = head
	return gui
end

local function loosen(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = true
		end
	end
end

local function makeHat(head: BasePart, look: LookCatalog.Look): Instance
	local model =
		AssetLibrary.clone({ model = assert(look.model, look.id), variant = look.variant }) :: Model
	model.Name = "Hat"
	loosen(model)
	-- The model is made for a head 1.2 studs wide.
	model:ScaleTo(math.clamp(head.Size.X / 1.2, 0.5, 2))
	local top = head:FindFirstChild("HatAttachment")
	local place = if top and top:IsA("Attachment")
		then top.WorldCFrame
		else head.CFrame * CFrame.new(0, head.Size.Y / 2, 0)
	model:PivotTo(place * CFrame.new(0, -0.12, 0))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = head
			weld.Part1 = part
			weld.Parent = part
			part.Anchored = false
		end
	end
	model.Parent = head.Parent
	return model
end

local function takeOff(player: Player, kind: string)
	local entry = worn[player] and worn[player][kind]
	if entry then
		entry.object:Destroy()
		worn[player][kind] = nil
	end
end

local function dress(
	player: Player,
	kind: "NameTag" | "Hat",
	make: (BasePart, LookCatalog.Look) -> Instance
)
	local character = player.Character
	local head = if character then character:FindFirstChild("Head") else nil
	local look = lookOf(player, kind)
	local entry = worn[player][kind]
	if
		entry
		and (
			not look
			or entry.id ~= look.id
			or entry.character ~= character
			or not entry.object:IsDescendantOf(Workspace)
		)
	then
		takeOff(player, kind)
		entry = nil
	end
	if look and not entry and character and head and head:IsA("BasePart") then
		worn[player][kind] = { character = character, id = look.id, object = make(head, look) }
	end
end

local function dismiss(player: Player)
	local robot = robots[player]
	if robot then
		robot.model:Destroy()
		robots[player] = nil
	end
end

local function check()
	for _, player in Players:GetPlayers() do
		worn[player] = worn[player] or {}
		dress(player, "NameTag", makeTag)
		dress(player, "Hat", makeHat)
		local look = lookOf(player, "Companion")
		if look and look.model and not robots[player] then
			local model =
				AssetLibrary.clone({ model = look.model, variant = look.variant }) :: Model
			model.Name = "Companion"
			loosen(model)
			robots[player] = { model = model, at = nil }
		elseif not look then
			dismiss(player)
		end
	end
end

local function follow(deltaTime: number)
	local camera = Workspace.CurrentCamera
	for player, robot in robots do
		local character = player.Character
		local root = if character then character.PrimaryPart else nil
		local near = root ~= nil
			and camera ~= nil
			and (root.Position - camera.CFrame.Position).Magnitude < ROBOT_DISTANCE
		if not near or not root then
			robot.model.Parent = nil
			robot.at = nil
			continue
		end
		-- Level with the ground, however the character leans.
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		local facing = if flat.Magnitude > 0.05 then flat.Unit else Vector3.zAxis
		local base = CFrame.lookAt(root.Position, root.Position + facing)
		local goal = base * CFrame.new(ROBOT_OFFSET)
		local at = robot.at
		if not at or (at.Position - goal.Position).Magnitude > ROBOT_JUMPS_BEYOND then
			at = goal
		else
			at = at:Lerp(goal, 1 - math.exp(-ROBOT_CATCH_UP * deltaTime))
		end
		robot.at = at
		local bob = if Preferences.allowsMotion() then math.sin(os.clock() * 2.4) * 0.18 else 0
		robot.model:PivotTo(at * CFrame.new(0, bob, 0))
		if not robot.model.Parent then
			robot.model.Parent = Workspace
		end
	end
end

function LookController.Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, kind in { "NameTag", "Hat" } do
			takeOff(player, kind)
		end
		worn[player] = nil
		dismiss(player)
	end)
	RunService.PreRender:Connect(follow)
	task.spawn(function()
		while true do
			check()
			task.wait(CHECK_SECONDS)
		end
	end)
end

return LookController
