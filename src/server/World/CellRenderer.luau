--!strict
-- Draws a plot's underground. A solid cell gets a part only once it touches open space, so an
-- untouched plot costs nothing however deep it is, and clients never learn what is in a hidden cell.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetCatalog = require(ReplicatedStorage.Shared.Config.AssetCatalog)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local MaterialCatalog = require(ReplicatedStorage.Shared.Config.MaterialCatalog)
local AssetLibrary = require(ReplicatedStorage.Shared.Util.AssetLibrary)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local Grid = require(ReplicatedStorage.Shared.Util.Grid)
local PlotRules = require(ReplicatedStorage.Shared.Util.PlotRules)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local OreField = require(script.Parent.OreField)

export type CellRenderer = {
	-- Call after the cell is marked open.
	reveal: (x: number, y: number, z: number) -> (),
	-- Call after a wall is built or removed on one side of an open cell. Ore would poke through it.
	refreshSide: (x: number, y: number, z: number, side: number) -> (),
}

type Material = MaterialCatalog.Material

local size = GameConfig.plotCells
local cellStuds = GameConfig.cellSizeStuds

local CellRenderer = {}

function CellRenderer.new(
	parent: Instance,
	plotId: number,
	isOpen: (index: number) -> boolean,
	hasWall: (x: number, y: number, z: number, side: number) -> boolean,
	materialAt: (x: number, y: number, z: number) -> Material
): CellRenderer
	local parts: { [number]: Part } = {}
	-- Nuggets on rock faces, by the open cell they stick out into and the side they are on.
	local deposits: { [number]: Instance } = {}

	local function draw(x: number, y: number, z: number)
		local index = Grid.toIndex(size, x, y, z)
		if parts[index] or isOpen(index) then
			return
		end
		local material = materialAt(x, y, z)

		local part = Instance.new("Part")
		part.Name = material.id
		part.Anchored = true
		part.CanTouch = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Material = Enum.Material.SmoothPlastic
		part.Size = Vector3.one * cellStuds
		part.CFrame = PlotSpace.cellFrame(plotId, x, y, z)
		-- Ore tints the rock around it, so it also shows in a floor or ceiling.
		local color = Color3.fromHex(OreField.base(MaterialCatalog, y).colorHex)
		if material.kind == "ore" then
			color = color:Lerp(Color3.fromHex(material.colorHex), 0.35)
		end
		-- Small shade changes keep the grid readable without textures.
		local shade = 0.9 + 0.1 * ((x * 7 + y * 5 + z * 3) % 4) / 3
		part.Color = Color3.new(color.R * shade, color.G * shade, color.B * shade)
		part.Parent = parent
		parts[index] = part
	end

	local function refreshSide(x: number, y: number, z: number, side: number)
		local dx, dz = BunkerLayout.back(side)
		local nx, nz = x + dx, z + dz
		local key = Grid.toIndex(size, x, y, z) * 4 + side
		local wanted: AssetCatalog.ModelRef? = nil
		if Grid.contains(size, nx, y, nz) and not isOpen(Grid.toIndex(size, nx, y, nz)) then
			if not hasWall(x, y, z, side) then
				wanted = AssetCatalog.deposits[materialAt(nx, y, nz).id]
			end
		end

		local current = deposits[key]
		if wanted and not current then
			local deposit = AssetLibrary.clone(wanted) :: Model
			deposit:PivotTo(
				PlotSpace.cellFrame(plotId, x, y, z)
					* CFrame.Angles(0, side * math.pi / 2, 0)
					* CFrame.new(0, -cellStuds / 2, cellStuds / 2)
			)
			for _, part in deposit:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanCollide = false
					part.CanQuery = false
					part.CastShadow = false
				end
			end
			deposit.Parent = parent
			deposits[key] = deposit
		elseif current and not wanted then
			current:Destroy()
			deposits[key] = nil
		end
	end

	local function reveal(x: number, y: number, z: number)
		local index = Grid.toIndex(size, x, y, z)
		-- Neighbors first, so there is never a gap to fall through.
		PlotRules.eachNeighbor(size, x, y, z, draw)
		for side = 0, 3 do
			refreshSide(x, y, z, side)
			local dx, dz = BunkerLayout.back(side)
			local nx, nz = x + dx, z + dz
			if Grid.contains(size, nx, y, nz) and isOpen(Grid.toIndex(size, nx, y, nz)) then
				refreshSide(nx, y, nz, (side + 2) % 4)
			end
		end
		local part = parts[index]
		if part then
			parts[index] = nil
			part:Destroy()
		end
	end

	return { reveal = reveal, refreshSide = refreshSide }
end

return CellRenderer
