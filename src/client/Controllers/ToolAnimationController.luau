--!strict
-- Moves characters while they use a tool, by turning their joints after the usual animations have run.
-- This needs no uploaded animation. It is only for looks: digging and repairs are decided elsewhere.
--
-- The player's own swings start at once. Other players' swings follow the InUse attribute that
-- ToolUseService puts on the tool.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PoseTrack = require(ReplicatedStorage.Shared.Util.PoseTrack)
local ToolMotionCatalog = require(ReplicatedStorage.Shared.Config.ToolMotionCatalog)
local Boosts = require(script.Parent.Parent.Boosts)

local BLEND_IN_SECONDS = 0.08
local BLEND_OUT_SECONDS = 0.15
local MAX_DISTANCE_STUDS = 120

-- Above zero, so that a tap released before the next frame still counts as a swing to finish.
local JUST_STARTED = 0.001

type Spinner = { weld: Weld, start: CFrame, pivot: CFrame, axis: Vector3, speed: number }

type Swing = {
	character: Model,
	tool: Tool,
	motion: ToolMotionCatalog.ToolMotion,
	joints: { [string]: any }, -- Motor6D or AnimationConstraint. Both have a Transform.
	spinners: { Spinner },
	using: boolean,
	progress: number,
	weight: number, -- 0 leaves the usual animation alone, and 1 replaces it.
	speed: number, -- Above 1 with a digging boost.
	spun: number, -- Seconds the moving pieces have been turning.
}

local ToolAnimationController = { Name = "ToolAnimationController" }

-- Fires with (character, tool) when a swing lands. Use it for sounds and dust.
local impact = Instance.new("BindableEvent")
ToolAnimationController.Impact = impact.Event

local swings: { [Tool]: Swing } = {}

local function motionFor(tool: Tool): ToolMotionCatalog.ToolMotion?
	local assetId = tool:GetAttribute("AssetId")
	if type(assetId) ~= "string" then
		return nil
	end
	return ToolMotionCatalog[(string.gsub(assetId, "^model%.", ""))]
end

-- New R15 characters use AnimationConstraint joints, and older ones use Motor6D.
local function findJoints(character: Model, pose: PoseTrack.Pose): { [string]: any }
	local joints: { [string]: any } = {}
	for _, item in character:GetDescendants() do
		local name = item.Name
		if item:IsA("AnimationConstraint") then
			if not pose[name] and item.Attachment0 then
				name = string.gsub(item.Attachment0.Name, "RigAttachment$", "")
			end
		elseif not item:IsA("Motor6D") then
			continue
		end
		if pose[name] then
			joints[name] = item
		end
	end
	return joints
end

-- Pieces such as the drill bit are welded to the handle, so they turn by moving their welds.
local function findSpinners(tool: Tool): { Spinner }
	local spinners: { Spinner } = {}
	for _, group in tool:GetChildren() do
		if not group:IsA("Model") or group:GetAttribute("Motion") ~= "Spin" then
			continue
		end
		local hub = group.PrimaryPart
		local hubWeld = if hub then hub:FindFirstChild("HandleWeld") else nil
		if not hub or not hubWeld or not hubWeld:IsA("Weld") then
			continue
		end
		local pivot = hubWeld.C0 * hub.PivotOffset
		for _, weld in group:GetDescendants() do
			if weld:IsA("Weld") then
				table.insert(spinners, {
					weld = weld,
					start = weld.C0,
					pivot = pivot,
					axis = group:GetAttribute("MotionAxis") :: Vector3,
					speed = math.rad(group:GetAttribute("MotionAmount") :: number),
				})
			end
		end
	end
	return spinners
end

-- Starts or stops the motion for a tool that a character is holding.
function ToolAnimationController.setUsing(tool: Tool, using: boolean)
	local swing = swings[tool]
	if swing then
		swing.using = using
		swing.speed = Boosts.digSpeed(Players:GetPlayerFromCharacter(swing.character))
		if using and swing.progress == 0 then
			swing.progress = JUST_STARTED
		end
		return
	end

	local character = tool.Parent
	local motion = motionFor(tool)
	if not using or not motion or not character or not character:IsA("Model") then
		return
	end
	swings[tool] = {
		character = character,
		tool = tool,
		motion = motion,
		joints = findJoints(character, motion.frames[1].pose),
		spinners = findSpinners(tool),
		using = true,
		progress = JUST_STARTED,
		weight = 0,
		speed = Boosts.digSpeed(Players:GetPlayerFromCharacter(character)),
		spun = 0,
	}
end

local function applyPose(swing: Swing)
	local pose = PoseTrack.sample(swing.motion.frames, swing.progress)
	for name, joint in swing.joints do
		local angles = pose[name]
		local goal =
			CFrame.fromEulerAnglesYXZ(math.rad(angles[1]), math.rad(angles[2]), math.rad(angles[3]))
		joint.Transform = joint.Transform:Lerp(goal, swing.weight)
	end
	for _, spinner in swing.spinners do
		local turn = CFrame.fromAxisAngle(spinner.axis, spinner.speed * swing.spun)
		spinner.weld.C0 = spinner.pivot * turn * spinner.pivot:Inverse() * spinner.start
	end
end

local function step(deltaTime: number)
	local camera = Workspace.CurrentCamera
	for tool, swing in swings do
		if tool.Parent ~= swing.character or not swing.character:IsDescendantOf(Workspace) then
			swings[tool] = nil
			continue
		end

		local motion = swing.motion
		local last = swing.progress
		-- A tap plays the whole swing. Letting go of a drill stops it at once.
		local moving = swing.using or (motion.finishCycle and last > 0)
		if moving then
			swing.weight = math.min(1, swing.weight + deltaTime / BLEND_IN_SECONDS)
			swing.spun += deltaTime
			local progress = last + deltaTime * swing.speed / motion.cycleSeconds
			if last < motion.impactAt and progress >= motion.impactAt then
				impact:Fire(swing.character, tool)
			end
			if progress >= 1 then
				progress = if swing.using then progress % 1 else 0
			end
			swing.progress = progress
		else
			swing.weight -= deltaTime / BLEND_OUT_SECONDS
			if swing.weight <= 0 then
				swings[tool] = nil
				continue
			end
		end

		local near = not camera
			or (swing.character:GetPivot().Position - camera.CFrame.Position).Magnitude
				< MAX_DISTANCE_STUDS
		if near then
			applyPose(swing)
		end
	end
end

local function watchTool(tool: Tool, isLocal: boolean): { RBXScriptConnection }
	if isLocal then
		return {
			tool.Activated:Connect(function()
				ToolAnimationController.setUsing(tool, true)
			end),
			tool.Deactivated:Connect(function()
				ToolAnimationController.setUsing(tool, false)
			end),
			tool.Unequipped:Connect(function()
				ToolAnimationController.setUsing(tool, false)
			end),
		}
	end
	local function follow()
		ToolAnimationController.setUsing(tool, tool:GetAttribute("InUse") == true)
	end
	follow()
	return { tool:GetAttributeChangedSignal("InUse"):Connect(follow) }
end

local function watchCharacter(character: Model, isLocal: boolean)
	local watched: { [Tool]: { RBXScriptConnection } } = {}
	local function add(child: Instance)
		if child:IsA("Tool") and not watched[child] then
			watched[child] = watchTool(child, isLocal)
		end
	end
	character.ChildAdded:Connect(add)
	character.ChildRemoved:Connect(function(child: Instance)
		if child:IsA("Tool") and watched[child] then
			for _, connection in watched[child] do
				connection:Disconnect()
			end
			watched[child] = nil
		end
	end)
	for _, child in character:GetChildren() do
		add(child)
	end
end

local function watchPlayer(player: Player)
	local isLocal = player == Players.LocalPlayer
	player.CharacterAdded:Connect(function(character: Model)
		watchCharacter(character, isLocal)
	end)
	if player.Character then
		watchCharacter(player.Character, isLocal)
	end
end

function ToolAnimationController.Start()
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	-- Joints must be turned after the character's animations have run and before physics.
	RunService.PreSimulation:Connect(step)
end

return ToolAnimationController
