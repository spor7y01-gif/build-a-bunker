--!strict
-- The see-through copy of a structure that shows where it would go. Green fits and red does not, and
-- BuildController puts the reason in words as well.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetCatalog = require(Shared.Config.AssetCatalog)
local AssetLibrary = require(Shared.Util.AssetLibrary)

local FITS = Color3.fromHex("#5CF27A")
local BLOCKED = Color3.fromHex("#FF4B3A")

local PlacementPreview = {}

local model: Model? = nil
local shownId: string? = nil
local shownFits: boolean? = nil

function PlacementPreview.hide()
	if model then
		model:Destroy()
	end
	model, shownId, shownFits = nil, nil, nil
end

local function create(structureId: string): Model
	local copy = AssetLibrary.clone(AssetCatalog.structures[structureId]) :: Model
	copy.Name = "PlacementPreview"
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
			item.CastShadow = false
			item.Material = Enum.Material.SmoothPlastic
			-- Parts that are hidden on purpose stay hidden.
			item.Transparency = math.max(item.Transparency, 0.45)
		elseif item:IsA("Light") then
			item:Destroy()
		end
	end
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.75
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = copy
	copy.Parent = Workspace
	return copy
end

function PlacementPreview.show(structureId: string, frame: CFrame, fits: boolean)
	if shownId ~= structureId then
		PlacementPreview.hide()
	end
	local copy = model or create(structureId)
	model, shownId = copy, structureId
	copy:PivotTo(frame)
	if shownFits ~= fits then
		shownFits = fits
		local color = if fits then FITS else BLOCKED
		for _, item in copy:GetDescendants() do
			if item:IsA("BasePart") then
				item.Color = color
			elseif item:IsA("Highlight") then
				item.FillColor = color
				item.OutlineColor = color
			end
		end
	end
end

return PlacementPreview
