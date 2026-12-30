--!strict
-- Makes copies of the models in ReplicatedStorage.Assets. Call it from the server for anything that
-- affects play, and from a client only for previews and effects.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetCatalog = require(script.Parent.Parent.Config.AssetCatalog)
local AssetStyles = require(script.Parent.Parent.Config.AssetStyles)
local PaintCatalog = require(script.Parent.Parent.Config.PaintCatalog)
local StructureCatalog = require(script.Parent.Parent.Config.StructureCatalog)
local Tiers = require(script.Parent.Tiers)

local AssetLibrary = {}

-- Restyles a model in place. Upgrading a wall from timber to concrete is one call to this. `overId` is a
-- second variant that goes on top, as in AssetStyles.resolve.
function AssetLibrary.applyVariant(model: Instance, variantId: string?, overId: string?)
	for _, part in model:GetDescendants() do
		local slot = part:GetAttribute("Slot")
		if part:IsA("BasePart") and type(slot) == "string" then
			local style = AssetStyles.resolve(slot, variantId, overId)
			part.Color = Color3.fromHex(style.colorHex)
			part.Material = (Enum.Material :: any)[style.material]
			part.Transparency = style.transparency or 0
			local light = part:FindFirstChildOfClass("PointLight")
			if light then
				light.Color = part.Color
			end
		end
	end
	model:SetAttribute("Variant", variantId)
end

-- Gives a placed structure the look of its tier and paint. Paint 0 is the normal color.
function AssetLibrary.style(model: Instance, structureId: string, tier: number, paintCode: number)
	for _, structure in StructureCatalog do
		if structure.id ~= structureId then
			continue
		end
		local entry = Tiers.get(structure, tier)
		if entry then
			AssetLibrary.applyVariant(model, entry.id, structure.collection)
		end
		local slot = structure.paintSlot
		if not slot then
			return
		end
		local variant = if entry then entry.id else nil
		local colorHex = AssetStyles.resolve(slot, variant, structure.collection).colorHex
		for _, paint in PaintCatalog do
			if paint.code == paintCode then
				colorHex = paint.colorHex
			end
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("Slot") == slot then
				part.Color = Color3.fromHex(colorHex)
			end
		end
	end
end

-- Returns a Model for structures and props, or a Tool for tools. The caller sets its Parent.
function AssetLibrary.clone(ref: AssetCatalog.ModelRef): Instance
	local folder = ReplicatedStorage:FindFirstChild("Assets")
	local template = if folder then folder:FindFirstChild(ref.model) else nil
	assert(template, `model "{ref.model}" is missing from ReplicatedStorage.Assets`)
	local copy = template:Clone()
	if ref.variant then
		AssetLibrary.applyVariant(copy, ref.variant)
	end
	return copy
end

return AssetLibrary
