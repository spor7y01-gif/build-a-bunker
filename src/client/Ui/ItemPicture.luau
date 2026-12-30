--!strict
-- A still picture of an item, made from its own model, so it needs no uploaded image.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetCatalog = require(Shared.Config.AssetCatalog)
local LookCatalog = require(Shared.Config.LookCatalog)
local MaterialCatalog = require(Shared.Config.MaterialCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local AssetLibrary = require(Shared.Util.AssetLibrary)
local Icons = require(script.Parent.Icons)

local VIEW = Vector3.new(-0.55, 0.45, -1).Unit
local FIELD_OF_VIEW = 30
-- How far away the camera stands, for each stud of the model's diagonal.
local DISTANCE = 1.75

local ItemPicture = {}

local REFS: { [string]: { [string]: AssetCatalog.ModelRef } } = {
	Structure = AssetCatalog.structures,
	Tool = AssetCatalog.tools,
	Material = AssetCatalog.pickups,
	Look = {},
}
for _, look in LookCatalog do
	if look.model then
		REFS.Look[look.id] = { model = look.model, variant = look.variant }
	end
end

-- `kind` is one from ItemIndex, or "Look" for one from LookCatalog, or "Icon" for one of ours. A material
-- without a model shows its color.
function ItemPicture.new(parent: Instance, kind: string, id: string): GuiObject
	if kind == "Icon" then
		local icon = Icons.new(parent, id, 58, UiTheme.color.heading)
		icon.Name = "Picture"
		return icon
	end
	local ref = REFS[kind][id]
	if not ref then
		local holder = Instance.new("Frame")
		holder.Name = "Picture"
		holder.BackgroundTransparency = 1
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.fromScale(0.62, 0.36)
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Color3.fromHex(UiTheme.color.neutral)
		for _, material in MaterialCatalog do
			if material.id == id then
				bar.BackgroundColor3 = Color3.fromHex(material.colorHex)
			end
		end
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, UiTheme.corner.small)
		corner.Parent = bar
		bar.Parent = holder
		holder.Parent = parent
		return holder
	end

	local frame = Instance.new("ViewportFrame")
	frame.Name = "Picture"
	frame.BackgroundTransparency = 1
	frame.Ambient = Color3.fromRGB(190, 190, 200)
	frame.LightColor = Color3.new(1, 1, 1)
	frame.LightDirection = Vector3.new(0.6, -1, 0.8)
	-- A Tool cannot be shown in a ViewportFrame's world, so its parts move into a plain model.
	local copy = AssetLibrary.clone(ref)
	local model = Instance.new("Model")
	for _, child in copy:GetChildren() do
		child.Parent = model
	end
	copy:Destroy()
	model.Parent = frame
	local box, extents = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.CFrame = CFrame.lookAt(box.Position + VIEW * extents.Magnitude * DISTANCE, box.Position)
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	return frame
end

return ItemPicture
