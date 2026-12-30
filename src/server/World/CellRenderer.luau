--!strict
-- Draws a plot's underground. A solid cell gets a part only once it touches open space, so an
-- untouched plot costs nothing however deep it is.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local MaterialCatalog = require(ReplicatedStorage.Shared.Config.MaterialCatalog)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local Grid = require(ReplicatedStorage.Shared.Util.Grid)
local PlotLayout = require(ReplicatedStorage.Shared.Util.PlotLayout)
local PlotRules = require(ReplicatedStorage.Shared.Util.PlotRules)

export type CellRenderer = {
	-- Call after the cell is marked open.
	reveal: (x: number, y: number, z: number) -> (),
}

local size = GameConfig.plotCells
local cellStuds = GameConfig.cellSizeStuds

-- The base material of a layer. Phase 2 adds ore on top of this, from the bunker's secret seed.
local function layerMaterial(y: number): MaterialCatalog.Material
	local found: MaterialCatalog.Material? = nil
	for _, material in MaterialCatalog do
		if material.kind == "base" and material.minLayer <= y then
			if not found or material.minLayer > found.minLayer then
				found = material
			end
		end
	end
	return assert(found, "no base material for this layer")
end

local CellRenderer = {}

function CellRenderer.new(
	parent: Instance,
	origin: CFrame,
	isOpen: (index: number) -> boolean
): CellRenderer
	local parts: { [number]: Part } = {}

	local function draw(x: number, y: number, z: number)
		local index = Grid.toIndex(size, x, y, z)
		if parts[index] or isOpen(index) then
			return
		end
		local material = layerMaterial(y)
		local lx, ly, lz =
			PlotLayout.cellCenter(size, cellStuds, WorldConfig.surfaceCapStuds, x, y, z)

		local part = Instance.new("Part")
		part.Name = material.id
		part.Anchored = true
		part.CanTouch = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Material = Enum.Material.SmoothPlastic
		part.Size = Vector3.one * cellStuds
		part.CFrame = origin * CFrame.new(lx, ly, lz)
		-- Small shade changes keep the grid readable without textures.
		local shade = 0.9 + 0.1 * ((x * 7 + y * 5 + z * 3) % 4) / 3
		local color = Color3.fromHex(material.colorHex)
		part.Color = Color3.new(color.R * shade, color.G * shade, color.B * shade)
		part.Parent = parent
		parts[index] = part
	end

	local function reveal(x: number, y: number, z: number)
		local index = Grid.toIndex(size, x, y, z)
		-- Neighbors first, so there is never a gap to fall through.
		PlotRules.eachNeighbor(size, x, y, z, draw)
		local part = parts[index]
		if part then
			parts[index] = nil
			part:Destroy()
		end
	end

	return { reveal = reveal }
end

return CellRenderer
