--!strict
-- Moves the moving pieces of nearby structures, as docs/ASSET_PIPELINE.md describes them, keeps their
-- lights and sounds going through MachineLooks, and lets
-- players open doors. The server only keeps whether a door is open.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BunkerLayout = require(ReplicatedStorage:WaitForChild("Shared").Util.BunkerLayout)
local MachineLooks = require(script.Parent.Parent.MachineLooks)
local NetworkController = require(script.Parent.NetworkController)

local TAG = "Structure"
local NEAR_STUDS = 70
local MAX_MOVING = 24
local REFRESH_SECONDS = 0.5
local SWING_SECONDS = 0.6
local SPIN_UP_SECONDS = 1.5

type Piece = {
	model: Model,
	structure: Model,
	kind: string,
	axis: Vector3,
	amount: number, -- Radians, or radians per second for "Spin".
	closed: CFrame, -- The pivot before any turning, relative to the structure.
	progress: number,
	speed: number, -- Of a spinning piece, from 0 to 1.
}

type Ranked = { piece: Piece, distance: number }

local MachineController = { Name = "MachineController" }

local pieces: { [Model]: { Piece } } = {}
local near: { Piece } = {}
local blink = false

local function findPieces(structure: Model): { Piece }
	local found: { Piece } = {}
	for _, item in structure:GetDescendants() do
		local kind = item:GetAttribute("Motion")
		if item:IsA("Model") and type(kind) == "string" then
			table.insert(found, {
				model = item,
				structure = structure,
				kind = kind,
				axis = item:GetAttribute("MotionAxis") :: Vector3,
				amount = math.rad(item:GetAttribute("MotionAmount") :: number),
				closed = structure:GetPivot():ToObjectSpace(item:GetPivot()),
				progress = 0,
				speed = 0,
			})
		end
	end
	return found
end

local function addPrompt(structure: Model)
	local catalog = BunkerLayout.structure(structure:GetAttribute("StructureId") :: string)
	if not catalog or not catalog.canOpen then
		return
	end
	local prompt = structure:FindFirstChild("DoorPrompt", true) :: ProximityPrompt?
	if not prompt then
		-- Parts arrive after the model while the world streams in, so this may have to wait a turn.
		local part = structure:FindFirstChildWhichIsA("BasePart")
		if not part then
			return
		end
		local attachment = Instance.new("Attachment")
		attachment.Parent = part
		-- Only works once it has a parent to measure from.
		attachment.WorldPosition = structure:GetPivot().Position + Vector3.new(0, 4, 0)
		local new = Instance.new("ProximityPrompt")
		new.Name = "DoorPrompt"
		new.ObjectText = catalog.displayName
		new.MaxActivationDistance = 10
		new.RequiresLineOfSight = false
		new.Parent = attachment
		prompt = new
	end
	(prompt :: ProximityPrompt).ActionText = if structure:GetAttribute("Open")
		then "Close"
		else "Open"
end

local function refresh()
	local character = Players.LocalPlayer.Character
	local camera = Workspace.CurrentCamera
	local here = if character then character:GetPivot().Position else camera.CFrame.Position

	blink = not blink
	local heard: MachineLooks.Heard = {}
	local ranked: { Ranked } = {}
	for _, item in CollectionService:GetTagged(TAG) do
		local structure = item :: Model
		local distance = (structure:GetPivot().Position - here).Magnitude
		if distance > NEAR_STUDS or not structure:FindFirstChildWhichIsA("BasePart", true) then
			continue
		end
		addPrompt(structure)
		MachineLooks.update(structure, distance, blink, heard)
		local own = pieces[structure]
		if not own then
			own = findPieces(structure)
			pieces[structure] = own
		end
		for _, piece in own do
			table.insert(ranked, { piece = piece, distance = distance })
		end
	end
	MachineLooks.playHeard(heard)
	table.sort(ranked, function(a: Ranked, b: Ranked): boolean
		return a.distance < b.distance
	end)
	near = {}
	for i = 1, math.min(#ranked, MAX_MOVING) do
		table.insert(near, ranked[i].piece)
	end
end

local function step(deltaTime: number)
	for _, piece in near do
		if piece.kind == "Spin" then
			-- Machines take a moment to get going, and to run down.
			local change = deltaTime / SPIN_UP_SECONDS
			piece.speed = if MachineLooks.runs(piece.structure)
				then math.min(1, piece.speed + change)
				else math.max(0, piece.speed - change)
			if piece.speed == 0 then
				continue
			end
			piece.progress = (piece.progress + piece.amount * piece.speed * deltaTime)
				% (2 * math.pi)
			local turn = CFrame.fromAxisAngle(piece.axis, piece.progress)
			piece.model:PivotTo(piece.structure:GetPivot() * piece.closed * turn)
		elseif piece.kind == "Swing" then
			local goal = if piece.structure:GetAttribute("Open") then 1 else 0
			if piece.progress ~= goal then
				local change = deltaTime / SWING_SECONDS
				piece.progress = if goal > piece.progress
					then math.min(goal, piece.progress + change)
					else math.max(goal, piece.progress - change)
				local eased = piece.progress * piece.progress * (3 - 2 * piece.progress)
				local turn = CFrame.fromAxisAngle(piece.axis, piece.amount * eased)
				piece.model:PivotTo(piece.structure:GetPivot() * piece.closed * turn)
			end
		end
	end
end

function MachineController.Start()
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(structure: Instance)
		pieces[structure :: Model] = nil
		MachineLooks.forget(structure :: Model)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local structure = prompt:FindFirstAncestorWhichIsA("Model")
		if prompt.Name == "DoorPrompt" and structure then
			NetworkController.send(
				"ToggleDoor",
				structure:GetAttribute("PlotId"),
				structure:GetAttribute("PlacementId")
			)
		end
	end)
	RunService.PreRender:Connect(step)
	task.spawn(function()
		while true do
			refresh()
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return MachineController
