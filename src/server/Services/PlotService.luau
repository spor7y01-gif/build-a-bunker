--!strict
-- Owns every plot: who has it, who may build on it, which cells are dug and what stands in them. Any
-- system that changes a bunker must go through this service, so ownership is always checked in one
-- place. It knows nothing about costs, tools or distance, which belong to DigService and BuildService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DisasterConfig = require(ReplicatedStorage.Shared.Config.DisasterConfig)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local BunkerTierCatalog = require(ReplicatedStorage.Shared.Config.BunkerTierCatalog)
local MaterialCatalog = require(ReplicatedStorage.Shared.Config.MaterialCatalog)
local PaintCatalog = require(ReplicatedStorage.Shared.Config.PaintCatalog)
local SaveConfig = require(ReplicatedStorage.Shared.Config.SaveConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local BuildCost = require(ReplicatedStorage.Shared.Util.BuildCost)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local BunkerSystems = require(ReplicatedStorage.Shared.Util.BunkerSystems)
local CellSet = require(ReplicatedStorage.Shared.Util.CellSet)
local Grid = require(ReplicatedStorage.Shared.Util.Grid)
local LifeSupport = require(ReplicatedStorage.Shared.Util.LifeSupport)
local PlotRules = require(ReplicatedStorage.Shared.Util.PlotRules)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Tiers = require(ReplicatedStorage.Shared.Util.Tiers)
local WearCodec = require(ReplicatedStorage.Shared.Util.WearCodec)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local CellRenderer = require(script.Parent.Parent.World.CellRenderer)
local OreField = require(script.Parent.Parent.World.OreField)
local PlotBuilder = require(script.Parent.Parent.World.PlotBuilder)
local StructureRenderer = require(script.Parent.Parent.World.StructureRenderer)
local WalletService = require(script.Parent.WalletService)
local WorldService = require(script.Parent.WorldService)

type Placement = BunkerLayout.Placement
type Material = MaterialCatalog.Material

-- What exists only while a plot is owned.
type Home = {
	owner: Player,
	bunker: PlayerSchema.Bunker,
	open: CellSet.CellSet,
	-- The same cells again, one set per layer. Each is published as an attribute on `contents`, so
	-- digging one cell sends 64 characters instead of the whole plot.
	layers: { [number]: CellSet.CellSet },
	deepestLayer: number,
	damage: { [number]: number },
	layout: BunkerLayout.BunkerLayout,
	cells: CellRenderer.CellRenderer,
	structures: StructureRenderer.StructureRenderer,
	contents: Folder,
	-- True until everything saved is in place. Nobody may change or save the bunker before that.
	loading: boolean,
	-- Who placed what during this visit, by placement. See `helperError`.
	placedBy: { [number]: number },
	-- Durability missing from damaged structures, by placement.
	wear: { [number]: number },
	-- What the bunker can stand up to. Nil after anything changed, until somebody asks.
	report: BunkerSystems.Report?,
	-- Stores, air and temperature. LifeSupportService moves them on and says what they mean for machines.
	systems: LifeSupport.State,
	conditions: BunkerSystems.Conditions,
	-- Whether the owner is about to be told what repairs cost.
	pricing: boolean,
}

-- What players who may build are allowed to do besides building.
export type HelperRules = { dig: boolean, remove: boolean }

type Plot = {
	id: number,
	site: PlotBuilder.Site,
	-- Attributes on this are how clients learn who owns the plot and who may build.
	state: Configuration,
	access: PlotRules.Access,
	helpers: HelperRules,
	home: Home?,
}

local size = GameConfig.plotCells
local VACANT_COLOR = WorldConfig.palette.concrete
local OWNED_COLOR = WorldConfig.palette.lamp
local NO_BUNKER = "no bunker here"
local NO_PERMISSION = "no permission"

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
	local owner = if plot.home then plot.home.owner else nil
	plot.state:SetAttribute("OwnerUserId", if owner then owner.UserId else 0)
	plot.state:SetAttribute("OwnerName", if owner then owner.DisplayName else "")
	if owner then
		local bunker = (plot.home :: Home).bunker
		local tier = BunkerTierCatalog[bunker.tier]
		plot.site.setSign(`{owner.DisplayName}'s\n{tier.displayName}`, OWNED_COLOR)
	else
		plot.site.setSign("Vacant Plot", VACANT_COLOR)
	end
end

local function setBuilder(plot: Plot, userId: number, allowed: boolean)
	plot.access.builders[userId] = if allowed then true else nil
	plot.state:SetAttribute(`Builder_{userId}`, if allowed then true else nil)
end

local function publishLayer(home: Home, y: number)
	home.contents:SetAttribute(`Open_{y}`, home.layers[y].serialize())
end

local function openCell(home: Home, x: number, y: number, z: number)
	home.open.add(Grid.toIndex(size, x, y, z))
	home.layers[y].add(x + z * size.x)
	home.report = nil
	if y > home.deepestLayer then
		home.deepestLayer = y
		home.contents:SetAttribute("DeepestLayer", y)
	end
	home.cells.reveal(x, y, z)
end

local function refreshWall(home: Home, placement: Placement)
	local structure = BunkerLayout.structure(placement.structureId)
	if structure and structure.slot == "Wall" then
		home.cells.refreshSide(placement.x, placement.y, placement.z, placement.rotation)
	end
end

-- From 0 to 1, where 1 is as good as new.
local function condition(home: Home, placementId: number): number
	local placement = home.layout.get(placementId)
	local wear = home.wear[placementId]
	if not placement or not wear then
		return 1
	end
	return 1 - math.min(1, wear / BunkerLayout.durability(placement.structureId, placement.tier))
end

-- What it costs to make everything as good as new at once, and how many structures need it.
local function repairPrice(home: Home): (number, number)
	local price, count = 0, 0
	for id in home.wear do
		local placement = home.layout.get(id)
		local structure = if placement then BunkerLayout.structure(placement.structureId) else nil
		if placement and structure then
			count += 1
			local worth = structure.price
			for paid = 1, placement.tier - 1 do
				local step = BuildCost.upgrade(structure, paid)
				worth += if step then step.cash else 0
			end
			price += worth * (1 - condition(home, id)) * DisasterConfig.repairPriceShare
		end
	end
	return math.ceil(price), count
end

-- Tells the owner's menu, once for everything that changes together.
local function publishRepairs(home: Home)
	if home.pricing then
		return
	end
	home.pricing = true
	task.defer(function()
		home.pricing = false
		local price, count = repairPrice(home)
		home.owner:SetAttribute("RepairPrice", price)
		home.owner:SetAttribute("RepairCount", count)
	end)
end

-- The report depends on condition only in steps this wide, and on what works.
local REPORT_CONDITION_STEP = 0.1

-- Only damaged structures carry Condition, and only those that stopped working carry Broken.
local function publishWear(home: Home, placementId: number)
	local model = home.structures.get(placementId)
	if model then
		local now = condition(home, placementId)
		local broken = now < DisasterConfig.brokenBelow
		local before = model:GetAttribute("Condition") :: number? or 1
		if
			broken ~= (model:GetAttribute("Broken") == true)
			or before // REPORT_CONDITION_STEP ~= now // REPORT_CONDITION_STEP
		then
			home.report = nil
		end
		if model:GetAttribute("Condition") ~= (if now < 1 then now else nil) then
			publishRepairs(home)
		end
		model:SetAttribute("Condition", if now < 1 then now else nil)
		model:SetAttribute("Broken", if broken then true else nil)
	end
end

local function show(home: Home, placement: Placement, model: Model)
	home.layout.add(placement)
	home.structures.show(placement, model)
	publishWear(home, placement.id)
	refreshWall(home, placement)
	home.report = nil
end

local function hide(home: Home, placement: Placement)
	home.layout.remove(placement.id)
	home.structures.remove(placement.id)
	refreshWall(home, placement)
	home.report = nil
	publishRepairs(home)
end

local function characterPositions(): { Vector3 }
	local positions: { Vector3 } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and character.PrimaryPart then
			table.insert(positions, character:GetPivot().Position)
		end
	end
	return positions
end

-- The plot's bunker if the player may change it, or nil and the reason they may not.
local function enter(player: Player, plotId: any): (Home?, string?)
	local plot = getPlot(plotId)
	if not plot or not plot.home then
		return nil, NO_BUNKER
	end
	if not PlotRules.canBuild(plot.access, player.UserId) then
		return nil, NO_PERMISSION
	end
	if plot.home.loading then
		return nil, "this bunker is still loading"
	end
	return plot.home, nil
end

-- Why somebody who may build here may still not change this structure. Helpers can always take back or
-- move what they placed themselves.
local function helperError(plotId: any, home: Home, player: Player, placementId: number): string?
	local plot = getPlot(plotId)
	if
		not plot
		or player == home.owner
		or plot.helpers.remove
		or home.placedBy[placementId] == player.UserId
	then
		return nil
	end
	return "the owner lets helpers change only what they placed themselves"
end

local function helperDigError(plotId: any, home: Home, player: Player): string?
	local plot = getPlot(plotId)
	if not plot or player == home.owner or plot.helpers.dig then
		return nil
	end
	return "the owner does not let helpers dig"
end

local function digError(home: Home, x: any, y: any, z: any): string?
	return PlotRules.digError(size, home.open.has, function(index: number): boolean
		return protected[index] == true
	end, x, y, z) or home.layout.digError(x, y, z)
end

local function dig(home: Home, x: number, y: number, z: number)
	openCell(home, x, y, z)
	publishLayer(home, y)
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

-- Storage crates add to what the owner can store.
local function refreshStorage(home: Home)
	local slots = 0
	for _, placement in home.layout.all() do
		local structure = BunkerLayout.structure(placement.structureId)
		slots += if structure then structure.storageSlots else 0
	end
	WalletService.refreshCapacity(home.owner, slots)
end

-- Gives the player the first free plot and builds their bunker in it. Returns false when the server
-- has no free plot, the save cannot be read, or the player leaves meanwhile. The plot is taken before
-- this first yields, so two players joining together cannot get the same one. A large bunker takes
-- several frames, so that joining does not freeze the server.
function PlotService.assign(player: Player, bunker: PlayerSchema.Bunker): boolean
	assert(not plotByOwner[player], `{player.Name} already has a plot`)
	local free: Plot? = nil
	for _, plot in plots do
		if not plot.home then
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

	local saved, problem = BunkerLayout.read(bunker.layout)
	if not saved then
		warn(`[PlotService] could not read the layout of {player.Name}: {problem}`)
		return false
	end

	local contents = Instance.new("Folder")
	contents.Name = `Bunker{plot.id}`
	contents:SetAttribute("PlotId", plot.id)
	local cells = Instance.new("Folder")
	cells.Name = "Cells"
	cells.Parent = contents
	local structures = Instance.new("Folder")
	structures.Name = "Structures"
	structures.Parent = contents

	local layout = BunkerLayout.new(open.has)
	local home: Home = {
		owner = player,
		bunker = bunker,
		open = open,
		layers = {},
		deepestLayer = 0,
		damage = {},
		layout = layout,
		cells = CellRenderer.new(
			cells,
			plot.id,
			open.has,
			layout.hasWall,
			function(x: number, y: number, z: number): Material
				return OreField.at(MaterialCatalog, bunker.seed, Grid.toIndex(size, x, y, z), y)
			end
		),
		structures = StructureRenderer.new(structures, plot.id),
		contents = contents,
		loading = true,
		placedBy = {},
		-- A saved placement's id is its position in the layout. The starter furniture's is too.
		wear = WearCodec.decode(bunker.wear),
		report = nil,
		systems = LifeSupport.load(bunker.systems),
		conditions = BunkerSystems.FINE,
		pricing = false,
	}
	plot.home = home
	plot.access = { ownerUserId = player.UserId, builders = {} }
	plot.helpers = { dig = true, remove = false }
	plotByOwner[player] = plot
	publishState(plot)

	-- In the world from the start, under its closed hatch. Adding a finished bunker of 12,000 parts at the end
	-- would stop the whole server for a third of a second.
	contents.Parent = WorldService.getFolder()

	local sliceEndsAt = os.clock() + SaveConfig.loadSliceSeconds
	-- Lets a frame pass when this one has had enough. Returns false when the player has left.
	local function carryOn(): boolean
		if os.clock() >= sliceEndsAt then
			task.wait()
			sliceEndsAt = os.clock() + SaveConfig.loadSliceSeconds
		end
		return plot.home == home
	end

	for _, cell in WorldConfig.starterOpenCells do
		open.add(Grid.toIndex(size, cell.x, cell.y, cell.z))
	end
	for y = 0, size.y - 1 do
		home.layers[y] = assert(CellSet.new(size.x * size.z))
	end
	for index = 0, Grid.count(size) - 1 do
		if open.has(index) then
			openCell(home, Grid.fromIndex(size, index))
			if not carryOn() then
				return false
			end
		end
	end
	for y = 0, size.y - 1 do
		publishLayer(home, y)
	end

	-- A structure may hang on another one that comes later in the list, so keep going while any fit.
	local waiting = saved
	local progress = true
	while progress and #waiting > 0 do
		progress = false
		local later: { Placement } = {}
		for _, placement in waiting do
			if
				layout.placeError(
					placement.structureId,
					placement.x,
					placement.y,
					placement.z,
					placement.rotation
				)
			then
				table.insert(later, placement)
			else
				show(home, placement, home.structures.build(placement))
				progress = true
				if not carryOn() then
					return false
				end
			end
		end
		waiting = later
	end
	-- Only a change to the catalog or the rules can cause this. The owner gets their money back.
	for _, placement in waiting do
		warn(`[PlotService] {placement.structureId} no longer fits in the bunker of {player.Name}`)
		local structure = assert(BunkerLayout.structure(placement.structureId))
		home.wear[placement.id] = nil
		WalletService.grant(player, BuildCost.total(structure, placement.tier))
	end

	PlotBuilder.buildStarter(contents, plot.site.origin, plot.id)
	plot.site.hatch.Parent = nil
	home.loading = false
	refreshStorage(home)
	return true
end

-- Copies the current state of the player's bunker into their save data. SessionService calls this
-- before each save. A bunker that is still loading is left as it was saved.
function PlotService.writeBack(player: Player)
	local plot = plotByOwner[player]
	local home = if plot then plot.home else nil
	if home and not home.loading then
		home.bunker.excavated = home.open.serialize()
		home.bunker.layout = home.layout.encode()
		local ids: { number } = {}
		for _, placement in home.layout.all() do
			table.insert(ids, placement.id)
		end
		home.bunker.wear = WearCodec.encode(ids, home.wear)
		home.bunker.systems = LifeSupport.save(home.systems, ids)
	end
end

-- Writes the bunker back to its save data and clears the plot for the next player.
function PlotService.release(player: Player)
	local plot = plotByOwner[player]
	local home = if plot then plot.home else nil
	if not plot or not home then
		return
	end
	evacuate(plot)
	PlotService.writeBack(player)

	for userId in table.clone(plot.access.builders) do
		setBuilder(plot, userId, false)
	end
	-- What VisitService wrote for this owner.
	for name in plot.state:GetAttributes() do
		if name == "Visits" or string.match(name, "^Named_") or string.match(name, "^Blocked_") then
			plot.state:SetAttribute(name, nil)
		end
	end
	home.contents:Destroy()
	plot.site.hatch.Parent = WorldService.getFolder()
	plot.home = nil
	plot.access = { ownerUserId = nil, builders = {} }
	plotByOwner[player] = nil
	publishState(plot)
end

-- Nil when nobody owns the plot.
function PlotService.getOwner(plotId: any): Player?
	local plot = getPlot(plotId)
	return if plot and plot.home then plot.home.owner else nil
end

-- The deepest layer that has been dug. The first layer is 0.
function PlotService.getDeepestLayer(plotId: any): number
	local plot = getPlot(plotId)
	return if plot and plot.home then plot.home.deepestLayer else 0
end

function PlotService.countStructures(plotId: any): number
	local plot = getPlot(plotId)
	return if plot and plot.home then #plot.home.layout.all() else 0
end

-- Shows the bunker's current tier on its sign.
function PlotService.refreshSign(owner: Player)
	local plot = plotByOwner[owner]
	if plot then
		publishState(plot)
	end
end

-- Tells clients which structures can be built in the owner's bunker. ProgressService decides.
function PlotService.setUnlocks(owner: Player, structureIds: { string })
	local plot = plotByOwner[owner]
	if plot and plot.home then
		plot.home.contents:SetAttribute("Unlocks", table.concat(structureIds, ","))
	end
end

-- Where new pickups and other temporary things in a bunker go. Cleared with the plot.
function PlotService.getContents(plotId: any): Folder?
	local plot = getPlot(plotId)
	return if plot and plot.home then plot.home.contents else nil
end

function PlotService.isOpen(plotId: any, x: any, y: any, z: any): boolean
	local plot = getPlot(plotId)
	return plot ~= nil
		and plot.home ~= nil
		and Grid.contains(size, x, y, z)
		and plot.home.open.has(Grid.toIndex(size, x, y, z))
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

-- Where clients read who owns a plot and who may do what there.
function PlotService.getState(plotId: any): Configuration?
	local plot = getPlot(plotId)
	return if plot then plot.state else nil
end

-- On the surface, in front of the way in.
function PlotService.getGate(plotId: number): CFrame
	return (getPlot(plotId) :: Plot).site.spawnPad.CFrame
end

-- What helpers in the owner's bunker may do.
function PlotService.setHelperRules(owner: Player, rules: HelperRules)
	local plot = plotByOwner[owner]
	if plot then
		plot.helpers = rules
	end
end

-- Whether a door stands open.
function PlotService.isDoorOpen(plotId: any, placementId: number): boolean
	local plot = getPlot(plotId)
	local model = if plot and plot.home then plot.home.structures.get(placementId) else nil
	return model ~= nil and model:GetAttribute("Open") == true
end

-- Lets another player in this server build in the owner's bunker, or stops them. VisitService decides.
function PlotService.setBuilder(owner: Player, targetUserId: number, allowed: boolean): boolean
	local plot = plotByOwner[owner]
	if not plot or targetUserId == owner.UserId then
		return false
	end
	if not Players:GetPlayerByUserId(targetUserId) then
		return false
	end
	if (plot.access.builders[targetUserId] == true) ~= allowed then
		setBuilder(plot, targetUserId, allowed)
	end
	return true
end

-- Opens one cell at once. Returns false and a reason when it is not allowed.
function PlotService.dig(player: Player, plotId: any, x: any, y: any, z: any): (boolean, string?)
	local home, denied = enter(player, plotId)
	if not home then
		return false, denied
	end
	local reason = helperDigError(plotId, home, player) or digError(home, x, y, z)
	if reason then
		return false, reason
	end
	dig(home, x, y, z)
	return true, nil
end

-- Hits a cell with a tool. Damage stays until the cell breaks, and builders share it. Returns whether
-- the hit counted, why not, and the material when the cell broke. The caller is responsible for tool,
-- distance and cooldown checks.
function PlotService.damageCell(
	player: Player,
	plotId: any,
	x: any,
	y: any,
	z: any,
	power: number
): (boolean, string?, Material?)
	local home, denied = enter(player, plotId)
	if not home then
		return false, denied, nil
	end
	local reason = helperDigError(plotId, home, player) or digError(home, x, y, z)
	if reason then
		return false, reason, nil
	end

	local index = Grid.toIndex(size, x, y, z)
	local material = OreField.at(MaterialCatalog, home.bunker.seed, index, y)
	local damage = (home.damage[index] or 0) + power
	if damage < material.hardness then
		home.damage[index] = damage
		home.contents:SetAttribute(`Damage_{index}`, damage / material.hardness)
		return true, nil, nil
	end
	home.damage[index] = nil
	home.contents:SetAttribute(`Damage_{index}`, nil)
	dig(home, x, y, z)
	return true, nil, material
end

function PlotService.getPlacement(plotId: any, placementId: any): Placement?
	local plot = getPlot(plotId)
	return if plot and plot.home then plot.home.layout.get(placementId) else nil
end

-- Adds a structure. `like` gives it a tier and paint, and the id of one that was removed. Returns the
-- placement, or nil and the reason it does not fit.
function PlotService.placeStructure(
	player: Player,
	plotId: any,
	structureId: string,
	x: number,
	y: number,
	z: number,
	rotation: number,
	like: { id: number?, tier: number, paint: number }?
): (Placement?, string?)
	local home, denied = enter(player, plotId)
	if not home then
		return nil, denied
	end
	local reason = home.layout.placeError(structureId, x, y, z, rotation)
	if reason then
		return nil, reason
	end
	local placement: Placement = {
		id = if like and like.id then like.id else home.layout.nextId(),
		structureId = structureId,
		x = x,
		y = y,
		z = z,
		rotation = rotation,
		tier = if like then like.tier else 1,
		paint = if like then like.paint else 0,
	}
	local model = home.structures.build(placement)
	if StructureRenderer.traps(model, structureId, characterPositions()) then
		model:Destroy()
		return nil, "someone is standing there"
	end
	show(home, placement, model)
	home.placedBy[placement.id] = player.UserId
	refreshStorage(home)
	return placement, nil
end

-- Returns the structure that was removed, or nil and the reason it cannot go.
function PlotService.removeStructure(
	player: Player,
	plotId: any,
	placementId: number
): (Placement?, string?)
	local home, denied = enter(player, plotId)
	if not home then
		return nil, denied
	end
	local reason = helperError(plotId, home, player, placementId)
		or home.layout.removeError(placementId)
	if reason then
		return nil, reason
	end
	local placement = assert(home.layout.get(placementId))
	hide(home, placement)
	home.wear[placementId] = nil
	home.systems.off[placementId] = nil
	refreshStorage(home)
	return placement, nil
end

-- Returns the structure as it was before the move, or nil and the reason it cannot move there.
function PlotService.moveStructure(
	player: Player,
	plotId: any,
	placementId: number,
	x: number,
	y: number,
	z: number,
	rotation: number
): (Placement?, string?)
	local home, denied = enter(player, plotId)
	if not home then
		return nil, denied
	end
	local reason = helperError(plotId, home, player, placementId)
		or home.layout.removeError(placementId)
	if reason then
		return nil, reason
	end
	local before = assert(home.layout.get(placementId))
	reason = home.layout.placeError(before.structureId, x, y, z, rotation, placementId)
	if reason then
		return nil, reason
	end

	local after = table.clone(before)
	after.x, after.y, after.z, after.rotation = x, y, z, rotation
	-- A new model, because clients turn the moving pieces of the old one.
	local model = home.structures.build(after)
	if StructureRenderer.traps(model, after.structureId, characterPositions()) then
		model:Destroy()
		return nil, "someone is standing there"
	end
	hide(home, before)
	show(home, after, model)
	return before, nil
end

-- Changes what a structure is made of and its color. Returns how it was before.
function PlotService.restyleStructure(
	player: Player,
	plotId: any,
	placementId: number,
	tier: number,
	paint: number
): (Placement?, string?)
	local home, denied = enter(player, plotId)
	if not home then
		return nil, denied
	end
	local before = home.layout.get(placementId)
	if not before then
		return nil, "it is no longer there"
	end
	-- Upgrading somebody's wall at your own cost is a gift, but painting it may not be.
	local denial = if paint ~= before.paint
		then helperError(plotId, home, player, placementId)
		else nil
	if denial then
		return nil, denial
	end
	local structure = assert(BunkerLayout.structure(before.structureId))
	if tier ~= before.tier and not Tiers.get(structure, tier) then
		return nil, "it cannot be upgraded"
	end
	if paint ~= before.paint then
		local known = paint == 0
		for _, entry in PaintCatalog do
			known = known or entry.code == paint
		end
		if not known or not structure.paintSlot then
			return nil, "it cannot be painted"
		end
	end
	home.layout.restyle(placementId, tier, paint)
	home.structures.restyle(assert(home.layout.get(placementId)))
	publishWear(home, placementId)
	home.report = nil
	return before, nil
end

-- Every structure in a bunker, oldest first.
function PlotService.getPlacements(plotId: any): { Placement }
	local plot = getPlot(plotId)
	return if plot and plot.home then plot.home.layout.all() else {}
end

-- Whether furniture, a machine or the entrance stairs fill a cell.
function PlotService.isBodyTaken(plotId: any, x: number, y: number, z: number): boolean
	local plot = getPlot(plotId)
	return plot ~= nil and plot.home ~= nil and plot.home.layout.hasBody(x, y, z)
end

-- The durability a structure has lost.
function PlotService.getWear(plotId: any, placementId: number): number
	local plot = getPlot(plotId)
	return if plot and plot.home then plot.home.wear[placementId] or 0 else 0
end

-- What the bunker can stand up to. Nil when nobody owns the plot or it is still loading.
function PlotService.getReport(plotId: any): BunkerSystems.Report?
	local plot = getPlot(plotId)
	local home = if plot then plot.home else nil
	if not home or home.loading then
		return nil
	end
	local report = home.report
	if not report then
		report = BunkerSystems.report({
			isOpen = home.open.has,
			placements = home.layout.all(),
			works = function(id: number): boolean
				return condition(home, id) >= DisasterConfig.brokenBelow
			end,
			isDoorOpen = function(id: number): boolean
				local model = home.structures.get(id)
				return model ~= nil and model:GetAttribute("Open") == true
			end,
			condition = function(id: number): number
				return condition(home, id)
			end,
			isOff = function(id: number): boolean
				return home.systems.off[id] == true
			end,
			conditions = home.conditions,
		})
		home.report = report
	end
	return report
end

-- The stores, air and temperature of a bunker, or nil as for getReport. Only LifeSupportService changes
-- them.
function PlotService.getSystems(plotId: any): (LifeSupport.State?, BunkerSystems.Conditions?)
	local plot = getPlot(plotId)
	local home = if plot then plot.home else nil
	if not home or home.loading then
		return nil, nil
	end
	return home.systems, home.conditions
end

function PlotService.setConditions(plotId: any, conditions: BunkerSystems.Conditions)
	local plot = getPlot(plotId)
	local home = if plot then plot.home else nil
	if home and not LifeSupport.sameConditions(home.conditions, conditions) then
		home.conditions = conditions
		home.report = nil
	end
end

-- Puts what each machine is doing on its model, as the Status attribute.
function PlotService.publishStatus(plotId: any, status: { [number]: string })
	local plot = getPlot(plotId)
	local home = if plot then plot.home else nil
	if home then
		for id, name in status do
			local model = home.structures.get(id)
			if model then
				model:SetAttribute("Status", name)
			end
		end
	end
end

-- Switches a machine on or off. Returns whether it is now off, or nil and the reason it cannot.
function PlotService.switchMachine(
	player: Player,
	plotId: any,
	placementId: number
): (boolean?, string?)
	local home, denied = enter(player, plotId)
	if not home then
		return nil, denied
	end
	local placement = home.layout.get(placementId)
	local structure = if placement then BunkerLayout.structure(placement.structureId) else nil
	if not structure or not BunkerSystems.canSwitch(structure) then
		return nil, "it has no switch"
	end
	local off = not home.systems.off[placementId]
	home.systems.off[placementId] = if off then true else nil
	home.report = nil
	return off, nil
end

-- How good a structure still is, from 0 to 1.
function PlotService.getCondition(plotId: any, placementId: number): number
	local plot = getPlot(plotId)
	return if plot and plot.home then condition(plot.home, placementId) else 1
end

-- What it costs to make everything in a bunker as good as new at once, and how many need it.
function PlotService.getRepairPrice(plotId: any): (number, number)
	local plot = getPlot(plotId)
	if not plot or not plot.home then
		return 0, 0
	end
	return repairPrice(plot.home)
end

-- Makes everything as good as new. The caller has taken the payment.
function PlotService.repairAll(player: Player, plotId: any): (boolean, string?)
	local home, denied = enter(player, plotId)
	if not home then
		return false, denied
	end
	local damaged = table.clone(home.wear)
	table.clear(home.wear)
	for id in damaged do
		publishWear(home, id)
	end
	return true, nil
end

-- Takes durability from a structure. It stays standing at zero, so damage never destroys a bunker.
-- Returns whether this made it stop working.
function PlotService.damageStructure(plotId: any, placementId: number, amount: number): boolean
	local plot = getPlot(plotId)
	local home = if plot then plot.home else nil
	local placement = if home then home.layout.get(placementId) else nil
	if home and placement and amount > 0 then
		local most = BunkerLayout.durability(placement.structureId, placement.tier)
		local worked = condition(home, placementId) >= DisasterConfig.brokenBelow
		home.wear[placementId] = math.min(most, (home.wear[placementId] or 0) + amount)
		publishWear(home, placementId)
		return worked and condition(home, placementId) < DisasterConfig.brokenBelow
	end
	return false
end

-- Returns durability to a structure, and says how much. The caller checks tool, distance and cooldown.
function PlotService.repairStructure(
	player: Player,
	plotId: any,
	placementId: number,
	amount: number
): (number?, string?)
	local home, denied = enter(player, plotId)
	if not home then
		return nil, denied
	end
	local wear = home.wear[placementId]
	if not wear then
		return nil, "nothing to repair"
	end
	home.wear[placementId] = if wear > amount then wear - amount else nil
	publishWear(home, placementId)
	return math.min(wear, amount), nil
end

-- Anyone may use a door, so visitors are never locked in. Returns false when there is no such door.
function PlotService.toggleDoor(plotId: any, placementId: number): boolean
	local plot = getPlot(plotId)
	local home = if plot then plot.home else nil
	local placement = if home then home.layout.get(placementId) else nil
	local structure = if placement then BunkerLayout.structure(placement.structureId) else nil
	local model = if home then home.structures.get(placementId) else nil
	if not model or not structure or not structure.canOpen then
		return false
	end
	local opening = model:GetAttribute("Open") ~= true
	for _, piece in model:GetDescendants() do
		if piece:IsA("Model") and piece:GetAttribute("Motion") == "Swing" then
			for _, part in piece:GetDescendants() do
				-- Remembers which parts block, so closing brings back the recipe's own collision.
				if part:IsA("BasePart") and (part.CanCollide or part:GetAttribute("Blocks")) then
					part:SetAttribute("Blocks", true)
					part.CanCollide = not opening
				end
			end
		end
	end
	model:SetAttribute("Open", opening)
	assert(home).report = nil
	return true
end

-- The plot and cell at a world position. The cell is nil on the surface.
function PlotService.locate(position: Vector3): (number?, Vector3?)
	return PlotSpace.locate(position)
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
			helpers = { dig = true, remove = false },
		}
		table.insert(plots, plot)
		publishState(plot)
	end
	sites.Parent = WorldService.getFolder()
	states.Parent = ReplicatedStorage
end

function PlotService.Start()
	-- Permission does not outlast a visit. VisitService forgets it as well.
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, plot in plots do
			if plot.access.builders[player.UserId] then
				setBuilder(plot, player.UserId, false)
			end
		end
	end)
end

return PlotService
