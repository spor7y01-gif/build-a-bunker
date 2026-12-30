--!strict
-- Signs over structures near the player that need something: always over broken ones and machines that
-- stopped, and over every damaged one while a repair tool is in hand.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MachineStatusCatalog =
	require(ReplicatedStorage:WaitForChild("Shared").Config.MachineStatusCatalog)
local HeldTool = require(script.Parent.HeldTool)
local Widgets = require(script.Parent.Ui.Widgets)

local TAG = "Structure"
local NEAR_STUDS = 45
local MOST = 14
local REFRESH_SECONDS = 0.25

type Near = { structure: Model, distance: number }
type Marker = { gui: BillboardGui, label: TextLabel, track: Frame, fill: Frame }

local DamageMarkers = {}

local markers: { [Model]: Marker } = {}

local function create(structure: Model, parent: Instance): Marker
	local gui = Instance.new("BillboardGui")
	gui.Name = "Damage"
	gui.Adornee = structure
	gui.AlwaysOnTop = true
	gui.Size = UDim2.fromOffset(110, 30)
	gui.MaxDistance = NEAR_STUDS + 10
	gui.ResetOnSpawn = false
	gui.Parent = parent
	local label = Widgets.text(gui, 13)
	label.Size = UDim2.new(1, 0, 0, 18)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextStrokeTransparency = 0.4
	label.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(0, 20)
	track.Size = UDim2.new(1, 0, 0, 8)
	track.BackgroundColor3 = Color3.fromHex("#2A2E38")
	track.Parent = gui
	Widgets.rounded(track, 4)
	local fill = Instance.new("Frame")
	fill.Parent = track
	Widgets.rounded(fill, 4)
	return { gui = gui, label = label, track = track, fill = fill }
end

-- What is wrong with a machine, if it stopped for a reason other than damage.
local function faultOf(structure: Model): MachineStatusCatalog.Status?
	local status = MachineStatusCatalog.byId[structure:GetAttribute("Status") :: any]
	return if status and status.level == "Fault" and status.id ~= "Broken" then status else nil
end

local function refresh(parent: Instance)
	local character = Players.LocalPlayer.Character
	local here = if character
		then character:GetPivot().Position
		else Workspace.CurrentCamera.CFrame.Position
	local repairing = HeldTool.get("Repair") ~= nil

	local wanted: { Near } = {}
	for _, item in CollectionService:GetTagged(TAG) do
		local structure = item :: Model
		if
			structure:GetAttribute("Broken")
			or faultOf(structure)
			or (repairing and structure:GetAttribute("Condition"))
		then
			local distance = (structure:GetPivot().Position - here).Magnitude
			if distance <= NEAR_STUDS then
				table.insert(wanted, { structure = structure, distance = distance })
			end
		end
	end
	table.sort(wanted, function(a: Near, b: Near): boolean
		return a.distance < b.distance
	end)

	local kept: { [Model]: boolean } = {}
	for i = 1, math.min(#wanted, MOST) do
		local structure = wanted[i].structure
		kept[structure] = true
		local marker = markers[structure]
		if not marker then
			marker = create(structure, parent)
			markers[structure] = marker
		end
		local condition = structure:GetAttribute("Condition") :: number? or 1
		local broken = structure:GetAttribute("Broken") == true
		local fault = if broken then nil else faultOf(structure)
		marker.label.Text = if broken
			then "Broken"
			elseif fault then fault.label
			else `{math.floor(condition * 100)}%`
		marker.track.Visible = fault == nil
		marker.fill.Size = UDim2.fromScale(condition, 1)
		marker.fill.BackgroundColor3 = Color3.fromHex(if broken then "#FF6A52" else "#FFD36B")
	end
	for structure, marker in markers do
		if not kept[structure] then
			marker.gui:Destroy()
			markers[structure] = nil
		end
	end
end

function DamageMarkers.start(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "DamageMarkers"
	folder.Parent = parent
	task.spawn(function()
		while true do
			refresh(folder)
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return DamageMarkers
