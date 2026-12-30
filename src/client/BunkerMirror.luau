--!strict
-- A client's copy of a bunker's cells and structures, read from what the server replicates. It only
-- colors previews. The server checks every request against its own copy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local WorldConfig = require(Shared.Config.WorldConfig)
local BunkerLayout = require(Shared.Util.BunkerLayout)
local CellSet = require(Shared.Util.CellSet)
local Grid = require(Shared.Util.Grid)
local PlotRules = require(Shared.Util.PlotRules)

export type Mirror = {
	contents: Instance,
	layout: BunkerLayout.BunkerLayout,
	-- Whether the bunker's owner has unlocked a structure.
	isUnlocked: (structureId: string) -> boolean,
	-- How far a cell is toward breaking, from 0 to 1.
	damage: (x: number, y: number, z: number) -> number,
	digError: (x: number, y: number, z: number) -> string?,
}

type Entry = { mirror: Mirror, connections: { RBXScriptConnection }, stale: boolean }

local size = GameConfig.plotCells
local cellsPerLayer = size.x * size.z

local protected: { [number]: boolean } = {}
for _, cell in WorldConfig.protectedCells do
	protected[Grid.toIndex(size, cell.x, cell.y, cell.z)] = true
end

local BunkerMirror = {}

local entries: { [Instance]: Entry } = {}

local function fill(layout: BunkerLayout.BunkerLayout, structures: Instance)
	for _, model in structures:GetChildren() do
		local id = model:GetAttribute("PlacementId")
		local cell = model:GetAttribute("Cell")
		if type(id) == "number" and typeof(cell) == "Vector3" then
			layout.add({
				id = id,
				structureId = model:GetAttribute("StructureId") :: string,
				x = cell.X,
				y = cell.Y,
				z = cell.Z,
				rotation = model:GetAttribute("Rotation") :: number,
				tier = model:GetAttribute("Tier") :: number,
				paint = model:GetAttribute("Paint") :: number,
			})
		end
	end
end

local function create(contents: Instance, structures: Instance): Entry
	local layers: { [number]: CellSet.CellSet } = {}
	local function readLayer(y: number)
		layers[y] = CellSet.new(cellsPerLayer, contents:GetAttribute(`Open_{y}`) :: string?)
	end
	local function isOpen(index: number): boolean
		local layer = layers[index // cellsPerLayer]
		return layer ~= nil and layer.has(index % cellsPerLayer)
	end
	for y = 0, size.y - 1 do
		readLayer(y)
	end

	local unlocked: { [string]: boolean } = {}
	local function readUnlocks()
		table.clear(unlocked)
		for _, id in string.split(contents:GetAttribute("Unlocks") :: string? or "", ",") do
			unlocked[id] = true
		end
	end
	readUnlocks()

	local layout = BunkerLayout.new(isOpen)
	fill(layout, structures)
	local mirror: Mirror = {
		contents = contents,
		layout = layout,
		isUnlocked = function(structureId: string): boolean
			return unlocked[structureId] == true
		end,
		damage = function(x: number, y: number, z: number): number
			local index = Grid.toIndex(size, x, y, z)
			return contents:GetAttribute(`Damage_{index}`) :: number? or 0
		end,
		digError = function(x: number, y: number, z: number): string?
			return PlotRules.digError(size, isOpen, function(index: number): boolean
				return protected[index] == true
			end, x, y, z) or layout.digError(x, y, z)
		end,
	}

	local entry: Entry = { mirror = mirror, connections = {}, stale = false }
	local function spoil()
		entry.stale = true
	end
	entry.connections = {
		contents.AttributeChanged:Connect(function(name: string)
			local y = string.match(name, "^Open_(%d+)$")
			if y then
				readLayer(tonumber(y) :: number)
			elseif name == "Unlocks" then
				readUnlocks()
			end
		end),
		structures.ChildAdded:Connect(spoil),
		structures.ChildRemoved:Connect(spoil),
		contents.Destroying:Connect(function()
			spoil()
			entries[contents] = nil
		end),
	}
	return entry
end

-- Nil when nobody owns the plot. Ask again each time instead of keeping the result.
function BunkerMirror.get(plotId: number): Mirror?
	local world = Workspace:FindFirstChild("World")
	local contents = if world then world:FindFirstChild(`Bunker{plotId}`) else nil
	local structures = if contents then contents:FindFirstChild("Structures") else nil
	if not contents or not structures then
		return nil
	end
	local entry = entries[contents]
	if not entry or entry.stale then
		if entry then
			for _, connection in entry.connections do
				connection:Disconnect()
			end
		end
		entry = create(contents, structures)
		entries[contents] = entry
	end
	return entry.mirror
end

return BunkerMirror
