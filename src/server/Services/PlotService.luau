--!strict
-- Owns every plot: who has it, who may build on it, and which cells are dug. Any system that changes
-- a bunker must go through this service, so ownership is always checked in one place.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local CellSet = require(ReplicatedStorage.Shared.Util.CellSet)
local Grid = require(ReplicatedStorage.Shared.Util.Grid)
local PlotLayout = require(ReplicatedStorage.Shared.Util.PlotLayout)
local PlotRules = require(ReplicatedStorage.Shared.Util.PlotRules)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local CellRenderer = require(script.Parent.Parent.World.CellRenderer)
local PlotBuilder = require(script.Parent.Parent.World.PlotBuilder)
local NetworkService = require(script.Parent.NetworkService)
local WorldService = require(script.Parent.WorldService)

type Plot = {
	id: number,
	site: PlotBuilder.Site,
	-- Attributes on this are how clients learn who owns the plot and who may build.
	state: Configuration,
	access: PlotRules.Access,
	owner: Player?,
	bunker: PlayerSchema.Bunker?,
	open: CellSet.CellSet?,
	renderer: CellRenderer.CellRenderer?,
	contents: Folder?, -- Everything that exists only while the plot is owned.
}

local size = GameConfig.plotCells
local VACANT_COLOR = WorldConfig.palette.concrete
local OWNED_COLOR = WorldConfig.palette.lamp
local NOT_OWNED = "the plot has no owner"

local PlotService = { Name = "PlotService" }

local plots: { Plot } = {}
local plotByOwner: { [Player]: Plot } = {}
local protected: { [number]: boolean } = {}

local function getPlot(plotId: any): Plot?
	for _, plot in plots do
		if plot.id == plotId then
			return plot
		end
	end
	return nil
end

local function publishState(plot: Plot)
	local owner = plot.owner
	plot.state:SetAttribute("OwnerUserId", if owner then owner.UserId else 0)
	plot.state:SetAttribute("OwnerName", if owner then owner.DisplayName else "")
	if owner then
		plot.site.setSign(`{owner.DisplayName}'s\nBunker`, OWNED_COLOR)
	else
		plot.site.setSign("Vacant Plot", VACANT_COLOR)
	end
end

local function setBuilder(plot: Plot, userId: number, allowed: boolean)
	plot.access.builders[userId] = if allowed then true else nil
	plot.state:SetAttribute(`Builder_{userId}`, if allowed then true else nil)
end

local function openCell(plot: Plot, x: number, y: number, z: number)
	local open = assert(plot.open, NOT_OWNED)
	local renderer = assert(plot.renderer, NOT_OWNED)
	open.add(Grid.toIndex(size, x, y, z))
	renderer.reveal(x, y, z)
end

-- Moves anyone in the bunker to the hub. Without this, visitors would be left inside solid ground
-- when the owner leaves.
local function evacuate(plot: Plot)
	local hub = WorldService.getHubSpawn().CFrame
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and character.PrimaryPart then
			local position = plot.site.origin:PointToObjectSpace(character:GetPivot().Position)
			if PlotBuilder.isUnderground(position.X, position.Y, position.Z) then
				character:PivotTo(hub * CFrame.new(0, 4, 0))
			end
		end
	end
end

-- Gives the player the first free plot and builds their bunker in it. Returns false when the server
-- has no free plot. Does not yield, so two players joining together cannot get the same one.
function PlotService.assign(player: Player, bunker: PlayerSchema.Bunker): boolean
	assert(not plotByOwner[player], `{player.Name} already has a plot`)
	local free: Plot? = nil
	for _, plot in plots do
		if not plot.owner then
			free = plot
			break
		end
	end
	if not free then
		return false
	end
	local plot: Plot = free

	local open = CellSet.new(Grid.count(size), bunker.excavated)
	if not open then
		-- Leave the unreadable save untouched and let the player visit instead of overwriting it.
		warn(`[PlotService] could not read the bunker of {player.Name}`)
		return false
	end

	plot.owner = player
	plot.bunker = bunker
	plot.open = open
	plot.access = { ownerUserId = player.UserId, builders = {} }
	plotByOwner[player] = plot

	local contents = Instance.new("Folder")
	contents.Name = `Bunker{plot.id}`
	local cells = Instance.new("Folder")
	cells.Name = "Cells"
	cells.Parent = contents
	plot.contents = contents
	plot.renderer = CellRenderer.new(cells, plot.site.origin, open.has)

	for _, cell in WorldConfig.starterOpenCells do
		open.add(Grid.toIndex(size, cell.x, cell.y, cell.z))
	end
	for index = 0, Grid.count(size) - 1 do
		if open.has(index) then
			openCell(plot, Grid.fromIndex(size, index))
		end
	end
	PlotBuilder.buildStarter(contents, plot.site.origin)
	contents.Parent = WorldService.getFolder()
	plot.site.hatch.Parent = nil

	publishState(plot)
	return true
end

-- Writes the bunker back to its save data and clears the plot for the next player.
function PlotService.release(player: Player)
	local plot = plotByOwner[player]
	if not plot then
		return
	end
	evacuate(plot)

	local bunker = assert(plot.bunker, NOT_OWNED)
	bunker.excavated = assert(plot.open, NOT_OWNED).serialize()

	for userId in table.clone(plot.access.builders) do
		setBuilder(plot, userId, false)
	end
	assert(plot.contents, NOT_OWNED):Destroy()
	plot.site.hatch.Parent = WorldService.getFolder()
	plot.contents = nil
	plot.renderer = nil
	plot.open = nil
	plot.bunker = nil
	plot.owner = nil
	plot.access = { ownerUserId = nil, builders = {} }
	plotByOwner[player] = nil
	publishState(plot)
end

function PlotService.getPlotId(player: Player): number?
	local plot = plotByOwner[player]
	return if plot then plot.id else nil
end

function PlotService.getSpawn(player: Player): SpawnLocation
	local plot = plotByOwner[player]
	return if plot then plot.site.spawnPad else WorldService.getHubSpawn()
end

-- The owner, and players the owner allowed. Everyone else may only visit.
function PlotService.canBuild(player: Player, plotId: any): boolean
	local plot = getPlot(plotId)
	return plot ~= nil and PlotRules.canBuild(plot.access, player.UserId)
end

-- Lets the owner allow or stop another player in this server from building.
function PlotService.setBuilder(owner: Player, targetUserId: number, allowed: boolean): boolean
	local plot = plotByOwner[owner]
	if not plot or targetUserId == owner.UserId then
		return false
	end
	if not Players:GetPlayerByUserId(targetUserId) then
		return false
	end
	setBuilder(plot, targetUserId, allowed)
	return true
end

-- Digs one cell. Returns false and a reason when it is not allowed. The caller is responsible for
-- tool, distance and cooldown checks, which arrive with digging in Phase 2.
function PlotService.dig(player: Player, plotId: any, x: any, y: any, z: any): (boolean, string?)
	local plot = getPlot(plotId)
	if not plot or not plot.open then
		return false, "no bunker here"
	end
	if not PlotRules.canBuild(plot.access, player.UserId) then
		return false, "no permission"
	end
	local reason = PlotRules.digError(size, plot.open.has, function(index: number): boolean
		return protected[index] == true
	end, x, y, z)
	if reason then
		return false, reason
	end
	openCell(plot, x, y, z)
	return true, nil
end

-- The plot and cell at a world position. The cell is nil on the surface.
function PlotService.locate(position: Vector3): (number?, Vector3?)
	for _, plot in plots do
		local point = plot.site.origin:PointToObjectSpace(position)
		local halfX = size.x * GameConfig.cellSizeStuds / 2
		local halfZ = size.z * GameConfig.cellSizeStuds / 2
		if math.abs(point.X) <= halfX and math.abs(point.Z) <= halfZ then
			local x, y, z = PlotLayout.cellAt(
				size,
				GameConfig.cellSizeStuds,
				WorldConfig.surfaceCapStuds,
				point.X,
				point.Y,
				point.Z
			)
			if x and y and z then
				return plot.id, Vector3.new(x, y, z)
			end
			return plot.id, nil
		end
	end
	return nil, nil
end

function PlotService.Init()
	for _, cell in WorldConfig.protectedCells do
		protected[Grid.toIndex(size, cell.x, cell.y, cell.z)] = true
	end

	local sites = Instance.new("Folder")
	sites.Name = "Plots"
	local states = Instance.new("Folder")
	states.Name = "PlotStates"
	for _, config in WorldConfig.plots do
		local site = PlotBuilder.buildSite(sites, config)
		local state = Instance.new("Configuration")
		state.Name = tostring(config.id)
		state:SetAttribute("SignPosition", site.spawnPad.Position + Vector3.new(0, 14, 0))
		state.Parent = states

		local plot: Plot = {
			id = config.id,
			site = site,
			state = state,
			access = { ownerUserId = nil, builders = {} },
		}
		table.insert(plots, plot)
		publishState(plot)
	end
	sites.Parent = WorldService.getFolder()
	states.Parent = ReplicatedStorage

	NetworkService.bind("SetBuilder", function(player: Player, userId: number, allowed: boolean)
		PlotService.setBuilder(player, userId, allowed)
	end)
end

function PlotService.Start()
	-- Permission does not outlast a visit, so an owner never has a builder they cannot see listed.
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, plot in plots do
			if plot.access.builders[player.UserId] then
				setBuilder(plot, player.UserId, false)
			end
		end
	end)
end

return PlotService
