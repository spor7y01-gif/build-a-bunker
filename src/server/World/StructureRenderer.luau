--!strict
-- Makes the models for one bunker's structures. Clients read the attributes on each model to know
-- what it is, and animate the moving pieces themselves.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetCatalog = require(ReplicatedStorage.Shared.Config.AssetCatalog)
local AssetLibrary = require(ReplicatedStorage.Shared.Util.AssetLibrary)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)

-- Room to leave around the middle of a character, in studs.
local CHARACTER_HALF_SIZE = Vector3.new(1, 2.4, 1)

export type StructureRenderer = {
	-- Makes the model without showing it, so it can still be refused.
	build: (placement: BunkerLayout.Placement) -> Model,
	show: (placement: BunkerLayout.Placement, model: Model) -> (),
	restyle: (placement: BunkerLayout.Placement) -> (),
	remove: (id: number) -> (),
	get: (id: number) -> Model?,
}

local StructureRenderer = {}

-- Whether the model would close in on any of these positions. Flat panels never trap anyone.
function StructureRenderer.traps(model: Model, structureId: string, positions: { Vector3 }): boolean
	local structure = BunkerLayout.structure(structureId)
	if structure and (structure.slot == "Floor" or structure.slot == "Ceiling") then
		return false
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then
			local room = part.Size / 2 + CHARACTER_HALF_SIZE
			for _, position in positions do
				local point = part.CFrame:PointToObjectSpace(position):Abs()
				if point.X < room.X and point.Y < room.Y and point.Z < room.Z then
					return true
				end
			end
		end
	end
	return false
end

function StructureRenderer.new(parent: Instance, plotId: number): StructureRenderer
	local models: { [number]: Model } = {}

	local function applyStyle(model: Model, placement: BunkerLayout.Placement)
		AssetLibrary.style(model, placement.structureId, placement.tier, placement.paint)
		model:SetAttribute("Tier", placement.tier)
		model:SetAttribute("Paint", placement.paint)
	end

	local function build(placement: BunkerLayout.Placement): Model
		local ref = AssetCatalog.structures[placement.structureId]
		local model = AssetLibrary.clone(ref) :: Model
		model.Name = placement.structureId
		model:PivotTo(
			PlotSpace.structureFrame(
				plotId,
				placement.structureId,
				placement.x,
				placement.y,
				placement.z,
				placement.rotation
			)
		)
		model:SetAttribute("StructureId", placement.structureId)
		model:SetAttribute("PlacementId", placement.id)
		model:SetAttribute("PlotId", plotId)
		model:SetAttribute("Cell", Vector3.new(placement.x, placement.y, placement.z))
		model:SetAttribute("Rotation", placement.rotation)
		applyStyle(model, placement)
		return model
	end

	return {
		build = build,
		show = function(placement: BunkerLayout.Placement, model: Model)
			models[placement.id] = model
			CollectionService:AddTag(model, "Structure")
			model.Parent = parent
		end,
		restyle = function(placement: BunkerLayout.Placement)
			applyStyle(models[placement.id], placement)
		end,
		remove = function(id: number)
			models[id]:Destroy()
			models[id] = nil
		end,
		get = function(id: number): Model?
			return models[id]
		end,
	}
end

return StructureRenderer
