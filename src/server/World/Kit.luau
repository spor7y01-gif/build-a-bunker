--!strict
-- Modular pieces that the hub, plots and scenery are built from. Everything is anchored, and small
-- decoration neither collides nor casts shadows, to stay cheap on phones.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

export type PartOptions = {
	name: string?,
	color: string, -- Hex, usually from WorldConfig.palette.
	material: Enum.Material?,
	shape: Enum.PartType?,
	transparency: number?,
	decoration: boolean?, -- No collision, shadow or raycasts.
}

local palette = WorldConfig.palette
local Kit = {}

function Kit.part(parent: Instance, size: Vector3, cframe: CFrame, options: PartOptions): Part
	local part = Instance.new("Part")
	part.Name = options.name or "Part"
	part.Anchored = true
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Shape = options.shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = cframe
	part.Color = Color3.fromHex(options.color)
	part.Material = options.material or Enum.Material.SmoothPlastic
	part.Transparency = options.transparency or 0
	if options.decoration then
		part.CanCollide = false
		part.CanQuery = false
		part.CastShadow = false
	end
	part.Parent = parent
	return part
end

-- A cylinder standing upright. Roblox cylinders lie along X.
function Kit.disc(
	parent: Instance,
	radius: number,
	height: number,
	base: CFrame,
	options: PartOptions
): Part
	options.shape = Enum.PartType.Cylinder
	return Kit.part(
		parent,
		Vector3.new(height, radius * 2, radius * 2),
		base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		options
	)
end

function Kit.model(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

-- Text on the front (-Z) face of a part.
function Kit.label(part: BasePart, text: string, colorHex: string): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.MaxDistance = 250

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.05, 0.1)
	label.Size = UDim2.fromScale(0.9, 0.8)
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.TextColor3 = Color3.fromHex(colorHex)
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	return label
end

-- A button that opens a menu. MenuController looks at the Station attribute.
function Kit.prompt(
	part: BasePart,
	objectText: string,
	actionText: string,
	station: string
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StationPrompt"
	prompt.ObjectText = objectText
	prompt.ActionText = actionText
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Station", station)
	prompt.Parent = part
	return prompt
end

function Kit.lamp(parent: Instance, cframe: CFrame, range: number): Part
	local bulb = Kit.part(parent, Vector3.new(1.6, 0.6, 1.6), cframe, {
		name = "Lamp",
		color = palette.lamp,
		material = Enum.Material.Neon,
		decoration = true,
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex(palette.lampLight)
	light.Range = range
	light.Brightness = 1
	light.Shadows = false
	light.Parent = bulb
	return bulb
end

function Kit.tree(parent: Instance, base: CFrame, scale: number, light: boolean)
	local tree = Kit.model(parent, "Tree")
	local color = if light then palette.leafLight else palette.leaf
	Kit.part(tree, Vector3.new(1.6, 7, 1.6) * scale, base * CFrame.new(0, 3.5 * scale, 0), {
		name = "Trunk",
		color = palette.wood,
	})
	for i, width in { 9, 7, 4.5 } do
		Kit.part(
			tree,
			Vector3.new(width, 3.6, width) * scale,
			base * CFrame.new(0, (4 + i * 3) * scale, 0) * CFrame.Angles(0, i * 0.6, 0),
			{ name = "Leaves", color = color, decoration = true }
		)
	end
end

function Kit.rock(parent: Instance, base: CFrame, scale: number)
	Kit.part(
		parent,
		Vector3.new(4, 3, 3.4) * scale,
		base * CFrame.new(0, 0.8 * scale, 0) * CFrame.Angles(0.35, 0, 0.25),
		{ name = "Rock", color = palette.rock }
	)
end

-- A stepped hill for the edge of the map.
function Kit.hill(parent: Instance, base: CFrame, width: number, height: number)
	local hill = Kit.model(parent, "Hill")
	local colors = { palette.leaf, palette.leafLight, palette.rock }
	for i, share in { 1, 0.7, 0.4 } do
		Kit.part(
			hill,
			Vector3.new(width * share, height / 3, width * share),
			base * CFrame.new(0, height * (i - 0.5) / 3, 0) * CFrame.Angles(0, i * 0.5, 0),
			{ name = "Step", color = colors[i] }
		)
	end
end

function Kit.crate(parent: Instance, base: CFrame, size: number)
	Kit.part(parent, Vector3.one * size, base * CFrame.new(0, size / 2, 0), {
		name = "Crate",
		color = palette.wood,
	})
	Kit.part(
		parent,
		Vector3.new(size + 0.2, size * 0.2, size + 0.2),
		base * CFrame.new(0, size / 2, 0),
		{ name = "CrateBand", color = palette.darkMetal, decoration = true }
	)
end

function Kit.lampPost(parent: Instance, base: CFrame)
	local post = Kit.model(parent, "LampPost")
	Kit.part(post, Vector3.new(0.8, 11, 0.8), base * CFrame.new(0, 5.5, 0), {
		name = "Post",
		color = palette.darkMetal,
	})
	Kit.lamp(post, base * CFrame.new(0, 11.3, 0), 24)
end

function Kit.spawnPad(parent: Instance, base: CFrame, size: number, colorHex: string): SpawnLocation
	local pad = Instance.new("SpawnLocation")
	pad.Name = "SpawnPad"
	pad.Anchored = true
	pad.Size = Vector3.new(size, 0.4, size)
	pad.CFrame = base * CFrame.new(0, 0.2, 0)
	pad.Color = Color3.fromHex(colorHex)
	pad.Material = Enum.Material.SmoothPlastic
	pad.TopSurface = Enum.SurfaceType.Smooth
	-- SpawnService always sets RespawnLocation, so no pad is ever picked at random.
	pad.Neutral = true
	pad.Duration = 3
	pad.Parent = parent
	return pad
end

return Kit
