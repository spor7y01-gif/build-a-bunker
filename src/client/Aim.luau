--!strict
-- What the player is pointing at: with the mouse or a tap, or with the middle of the screen on
-- gamepads and for touch buttons.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local PlotSpace = require(ReplicatedStorage:WaitForChild("Shared").Util.PlotSpace)

export type Target = {
	plotId: number,
	origin: CFrame,
	openCell: Vector3?, -- The space in front of the surface.
	solidCell: Vector3?, -- The rock behind it, when the surface is rock.
	structure: Model?, -- The structure that the surface belongs to.
	position: Vector3,
	normal: Vector3, -- In the plot's own directions.
}

local MAX_DISTANCE = 150
-- Far enough off a surface to be clearly in one cell.
local NUDGE = 0.3

local Aim = {}

local function structureOf(instance: Instance): Model?
	local model = instance:FindFirstAncestorWhichIsA("Model")
	while model and model:GetAttribute("StructureId") == nil do
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return model
end

function Aim.cast(fromMiddle: boolean): Target?
	local camera = Workspace.CurrentCamera
	local point = if fromMiddle
		then camera.ViewportSize / 2
		else UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(point.X, point.Y)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excluded = {} :: { Instance }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(excluded, player.Character)
		end
	end
	params.FilterDescendantsInstances = excluded

	local hit = Workspace:Raycast(ray.Origin, ray.Direction * MAX_DISTANCE, params)
	if not hit then
		return nil
	end
	local plotId, openCell = PlotSpace.locate(hit.Position + hit.Normal * NUDGE)
	if not plotId then
		return nil
	end
	local solidCell: Vector3? = nil
	if hit.Instance.Parent and hit.Instance.Parent.Name == "Cells" then
		local _, cell = PlotSpace.locate(hit.Position - hit.Normal * NUDGE)
		solidCell = cell
	end
	local origin = PlotSpace.origin(plotId)
	return {
		plotId = plotId,
		origin = origin,
		openCell = openCell,
		solidCell = solidCell,
		structure = structureOf(hit.Instance),
		position = hit.Position,
		normal = origin:VectorToObjectSpace(hit.Normal),
	}
end

-- The quarter turn whose back faces closest to a direction in the plot.
function Aim.rotationToward(x: number, z: number): number
	if math.abs(z) >= math.abs(x) then
		return if z >= 0 then 0 else 2
	end
	return if x >= 0 then 1 else 3
end

-- Whether a menu is under the pointer, so that a click on it is not also a click on the world.
function Aim.overMenu(): boolean
	local point = UserInputService:GetMouseLocation()
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return false
	end
	-- GetMouseLocation counts the top bar and this does not.
	local inset = game:GetService("GuiService"):GetGuiInset()
	for _, object in playerGui:GetGuiObjectsAtPosition(point.X - inset.X, point.Y - inset.Y) do
		if object.Active then
			return true
		end
	end
	return false
end

return Aim
