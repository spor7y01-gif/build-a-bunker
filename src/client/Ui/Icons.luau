--!strict
-- The interface's icons. Each uses our uploaded image once AssetCatalog has its id. Until then it is
-- drawn from a few plain shapes on a grid of 24 by 24, which needs no upload.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetCatalog = require(ReplicatedStorage:WaitForChild("Shared").Config.AssetCatalog)

-- x, y, width, height and corner radius on the grid. A ring is an outline this thick.
type Shape =
	{ x: number, y: number, w: number, h: number, r: number?, ring: number?, turn: number? }

local GRID = 24

-- Turned shapes are not clipped by scrolling lists, so only icons that never stand in one may use `turn`.
local shapes: { [string]: { Shape } } = {
	Bunker = {
		{ x = 8, y = 3, w = 8, h = 5, r = 2 },
		{ x = 2, y = 9, w = 20, h = 4, r = 1 },
		{ x = 3, y = 14, w = 6, h = 7, r = 1 },
		{ x = 15, y = 14, w = 6, h = 7, r = 1 },
	},
	Power = {
		{ x = 11, y = 2, w = 6, h = 7, r = 1 },
		{ x = 6, y = 9, w = 12, h = 5, r = 1 },
		{ x = 7, y = 14, w = 6, h = 8, r = 1 },
	},
	Backpack = {
		{ x = 8, y = 3, w = 8, h = 8, r = 4, ring = 2 },
		{ x = 4, y = 7, w = 16, h = 7, r = 3 },
		{ x = 4, y = 15, w = 16, h = 6, r = 2 },
	},
	Tools = {
		{ x = 3, y = 3, w = 14, h = 7, r = 2 },
		{ x = 18, y = 5, w = 3, h = 3, r = 1 },
		{ x = 8, y = 11, w = 4, h = 11, r = 2 },
	},
	Trade = {
		{ x = 2, y = 5, w = 14, h = 4, r = 1 },
		{ x = 17, y = 3, w = 4, h = 8, r = 2 },
		{ x = 8, y = 15, w = 14, h = 4, r = 1 },
		{ x = 3, y = 13, w = 4, h = 8, r = 2 },
	},
	Quests = {
		{ x = 2, y = 4, w = 4, h = 4, r = 1 },
		{ x = 8, y = 4, w = 14, h = 4, r = 1 },
		{ x = 2, y = 10, w = 4, h = 4, r = 1 },
		{ x = 8, y = 10, w = 14, h = 4, r = 1 },
		{ x = 2, y = 16, w = 4, h = 4, r = 1 },
		{ x = 8, y = 16, w = 10, h = 4, r = 1 },
	},
	Achievements = {
		{ x = 3, y = 4, w = 18, h = 7, r = 3, ring = 2 },
		{ x = 6, y = 2, w = 12, h = 12, r = 4 },
		{ x = 10, y = 14, w = 4, h = 4 },
		{ x = 6, y = 18, w = 12, h = 4, r = 1 },
	},
	Leaderboards = {
		{ x = 2, y = 12, w = 6, h = 10, r = 1 },
		{ x = 9, y = 3, w = 6, h = 19, r = 1 },
		{ x = 16, y = 8, w = 6, h = 14, r = 1 },
	},
	Profile = {
		{ x = 7, y = 2, w = 10, h = 10, r = 5 },
		{ x = 3, y = 14, w = 18, h = 8, r = 5 },
	},
	People = {
		{ x = 4, y = 3, w = 7, h = 7, r = 4 },
		{ x = 2, y = 12, w = 11, h = 9, r = 4 },
		{ x = 14, y = 5, w = 6, h = 6, r = 3 },
		{ x = 14, y = 13, w = 8, h = 8, r = 3 },
	},
	Showcase = {
		{ x = 7, y = 3, w = 10, h = 7, r = 2 },
		{ x = 10, y = 11, w = 4, h = 5 },
		{ x = 4, y = 17, w = 16, h = 4, r = 1 },
	},
	Challenges = {
		{ x = 4, y = 6, w = 16, h = 16, r = 8, ring = 2 },
		{ x = 10, y = 2, w = 4, h = 3, r = 1 },
		{ x = 11, y = 9, w = 2, h = 6 },
		{ x = 11, y = 13, w = 5, h = 2 },
	},
	Items = {
		{ x = 3, y = 3, w = 8, h = 8, r = 2 },
		{ x = 13, y = 3, w = 8, h = 8, r = 2 },
		{ x = 3, y = 13, w = 8, h = 8, r = 2 },
		{ x = 13, y = 13, w = 8, h = 8, r = 2 },
	},
	Warning = {
		{ x = 3, y = 3, w = 18, h = 18, r = 9, ring = 2 },
		{ x = 10.5, y = 6, w = 3, h = 7, r = 1 },
		{ x = 10.5, y = 14.5, w = 3, h = 3, r = 1 },
	},
	Shop = {
		{ x = 8, y = 3, w = 8, h = 9, r = 4, ring = 2 },
		{ x = 3, y = 8, w = 18, h = 13, r = 3 },
	},
	Settings = {
		{ x = 2, y = 5, w = 20, h = 2 },
		{ x = 13, y = 3, w = 5, h = 6, r = 2 },
		{ x = 2, y = 11, w = 20, h = 2 },
		{ x = 5, y = 9, w = 5, h = 6, r = 2 },
		{ x = 2, y = 17, w = 20, h = 2 },
		{ x = 14, y = 15, w = 5, h = 6, r = 2 },
	},
	Cash = {
		{ x = 3, y = 3, w = 18, h = 18, r = 9, ring = 2 },
		{ x = 9, y = 7, w = 6, h = 10, r = 3 },
	},
	Locked = {
		{ x = 8, y = 4, w = 8, h = 10, r = 4, ring = 2 },
		{ x = 4, y = 10, w = 16, h = 11, r = 2 },
	},
	Build = {
		{ x = 2, y = 4, w = 9, h = 5, r = 1 },
		{ x = 12, y = 4, w = 10, h = 5, r = 1 },
		{ x = 2, y = 10, w = 5, h = 5, r = 1 },
		{ x = 8, y = 10, w = 9, h = 5, r = 1 },
		{ x = 18, y = 10, w = 4, h = 5, r = 1 },
		{ x = 2, y = 16, w = 9, h = 5, r = 1 },
		{ x = 12, y = 16, w = 10, h = 5, r = 1 },
	},
	Menu = {
		{ x = 3, y = 5, w = 18, h = 3, r = 1 },
		{ x = 3, y = 11, w = 18, h = 3, r = 1 },
		{ x = 3, y = 17, w = 18, h = 3, r = 1 },
	},
	Close = {
		{ x = 3, y = 10, w = 18, h = 4, r = 1, turn = 45 },
		{ x = 3, y = 10, w = 18, h = 4, r = 1, turn = -45 },
	},
	Search = {
		{ x = 4, y = 4, w = 11, h = 11, r = 6, ring = 2.5 },
		{ x = 13, y = 16, w = 8, h = 3, r = 1, turn = 45 },
	},
}

local Icons = {}

-- `size` is in units. The caller sets position and layout order.
function Icons.new(parent: Instance, name: string, size: number, colorHex: string): GuiObject
	local color = Color3.fromHex(colorHex)
	local uploaded = AssetCatalog.images[name]
	if uploaded and uploaded.robloxId > 0 then
		local image = Instance.new("ImageLabel")
		image.Name = "Icon"
		image.BackgroundTransparency = 1
		image.Image = `rbxassetid://{uploaded.robloxId}`
		image.ImageColor3 = color
		image.Size = UDim2.fromOffset(size, size)
		image.Parent = parent
		return image
	end
	local recipe = shapes[name]
	assert(recipe, `there is no icon "{name}"`)
	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromOffset(size, size)
	for _, shape in recipe do
		local part = Instance.new("Frame")
		part.BorderSizePixel = 0
		part.AnchorPoint = Vector2.new(0.5, 0.5)
		part.Position =
			UDim2.fromScale((shape.x + shape.w / 2) / GRID, (shape.y + shape.h / 2) / GRID)
		part.Size = UDim2.fromScale(shape.w / GRID, shape.h / GRID)
		part.BackgroundColor3 = color
		part.Rotation = shape.turn or 0
		if shape.r then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, shape.r * size / GRID)
			corner.Parent = part
		end
		if shape.ring then
			part.BackgroundTransparency = 1
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = shape.ring * size / GRID
			stroke.Color = color
			stroke.Parent = part
		end
		part.Parent = icon
	end
	icon.Parent = parent
	return icon
end

function Icons.recolor(icon: GuiObject, colorHex: string)
	local color = Color3.fromHex(colorHex)
	if icon:IsA("ImageLabel") then
		icon.ImageColor3 = color
	end
	for _, part in icon:GetDescendants() do
		if part:IsA("Frame") then
			part.BackgroundColor3 = color
		elseif part:IsA("UIStroke") then
			part.Color = color
		end
	end
end

return Icons
