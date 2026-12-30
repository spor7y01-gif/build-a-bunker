--!strict
-- Turns a recipe into Roblox instances. The result is the same on every run, so the tests can compare
-- it with the committed files.
local roblox = require("@lune/roblox")

local AssetStyles = require("../../src/shared/Config/AssetStyles")
local Kit = require("../../assets/source/Kit")

local CFrame, Vector3, Color3, Enum = roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.Enum

local ModelBuilder = {}

-- Listed here, not found by scanning, so a new file cannot be left out without a decision.
ModelBuilder.recipes = {} :: { Kit.Recipe }
for _, list in
	{
		require("../../assets/source/Tools"),
		require("../../assets/source/Construction"),
		require("../../assets/source/Machinery"),
		require("../../assets/source/Props"),
		require("../../assets/source/Collections"),
	}
do
	table.move(list, 1, #list, #ModelBuilder.recipes + 1, ModelBuilder.recipes)
end

local classes = { Wedge = "WedgePart", Truss = "TrussPart" }

local function vector(v: Kit.Vec): any
	return Vector3.new(v[1], v[2], v[3])
end

local function buildPart(part: Kit.Part, variantId: string?, isTool: boolean): any
	local instance = roblox.Instance.new(classes[part.shape] or "Part") :: any
	instance.Name = part.name
	if not classes[part.shape] then
		instance.Shape = Enum.PartType[part.shape]
	end
	instance.Size = vector(part.size)
	local r = part.rotation
	instance.CFrame = CFrame.new(part.position[1], part.position[2], part.position[3])
		* CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3]))
	instance.TopSurface = Enum.SurfaceType.Smooth
	instance.BottomSurface = Enum.SurfaceType.Smooth

	-- Only the few parts marked `collide` take part in physics. Details are for looks.
	instance.Anchored = not isTool
	instance.Massless = isTool
	instance.CanCollide = part.collide and not isTool
	instance.CanTouch = false
	instance.CanQuery = part.collide and not isTool
	local largest = math.max(part.size[1], part.size[2], part.size[3])
	instance.CastShadow = not part.hidden and largest >= 2

	if part.hidden then
		instance.Transparency = 1
	else
		local style = AssetStyles.resolve(part.slot, variantId)
		instance.Color = Color3.fromHex(style.colorHex)
		instance.Material = Enum.Material[style.material]
		instance.Transparency = style.transparency or 0
		instance:SetAttribute("Slot", part.slot)
		if part.light then
			local light = roblox.Instance.new("PointLight") :: any
			light.Color = instance.Color
			light.Range = part.light.range
			light.Brightness = part.light.brightness
			light.Shadows = false
			light.Parent = instance
		end
	end
	return instance
end

function ModelBuilder.build(recipe: Kit.Recipe): any
	local isTool = recipe.kind == "Tool"
	local variantId = if recipe.variants then recipe.variants[1] else nil
	local root = roblox.Instance.new(if isTool then "Tool" else "Model") :: any
	root.Name = recipe.id
	root:SetAttribute("AssetId", `model.{recipe.id}`)
	if variantId then
		root:SetAttribute("Variant", variantId)
	end

	local groups: { [string]: any } = {}
	local handle: any = nil
	for index, part in recipe.parts do
		local instance = buildPart(part, variantId, isTool)
		local parent = root
		if part.group then
			local group = groups[part.group]
			if not group then
				group = roblox.Instance.new("Model") :: any
				group.Name = part.group
				local motion = assert(recipe.motions and recipe.motions[part.group], part.group)
				group:SetAttribute("Motion", motion.kind)
				group:SetAttribute("MotionAxis", vector(motion.axis))
				group:SetAttribute("MotionAmount", motion.amount)
				group.Parent = root
				group.PrimaryPart = instance
				-- Lines the group's pivot up with the model's axes, whatever way the part is turned.
				instance.PivotOffset = instance.CFrame:Inverse()
					* CFrame.new(instance.CFrame.Position)
				groups[part.group] = group
			end
			parent = group
		end
		instance.Parent = parent

		if index == 1 then
			handle = instance
			if isTool then
				root.CanBeDropped = false
				root.RequiresHandle = true
				-- Holds the tool by the recipe's origin and axes. Without this the hand follows the
				-- handle's own axes, and a cylinder's run sideways.
				root.Grip = instance.CFrame:Inverse()
			else
				root.PrimaryPart = instance
				instance.PivotOffset = instance.CFrame:Inverse()
			end
		elseif isTool then
			-- Every piece hangs from the handle. A moving group is turned by changing C0.
			local weld = roblox.Instance.new("Weld") :: any
			weld.Name = "HandleWeld"
			weld.Part0 = handle
			weld.Part1 = instance
			weld.C0 = handle.CFrame:Inverse() * instance.CFrame
			weld.C1 = CFrame.new()
			weld.Parent = instance
		end
	end
	return root
end

function ModelBuilder.serialize(recipe: Kit.Recipe): buffer | string
	return roblox.serializeModel({ ModelBuilder.build(recipe) })
end

return ModelBuilder
