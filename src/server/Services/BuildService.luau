--!strict
-- Building requests from clients. It checks distance, unlocks and cost, charges and refunds, and
-- remembers each player's recent actions so that they can undo them. PlotService checks permission and
-- whether things fit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildConfig = require(ReplicatedStorage.Shared.Config.BuildConfig)
local PaintCatalog = require(ReplicatedStorage.Shared.Config.PaintCatalog)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local BuildCost = require(ReplicatedStorage.Shared.Util.BuildCost)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local DisasterState = require(script.Parent.Parent.Disasters.DisasterState)
local EntitlementService = require(script.Parent.EntitlementService)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local ProgressService = require(script.Parent.ProgressService)
local RubbleService = require(script.Parent.RubbleService)
local ToolService = require(script.Parent.ToolService)
local WalletService = require(script.Parent.WalletService)

type Placement = BunkerLayout.Placement

-- `run` puts things back and returns why it could not, or nil.
type Step = { plotId: number, contents: Folder, at: number, run: () -> string? }

local REACH_MARGIN_STUDS = 6
-- As in DigService: messages do not arrive evenly spaced.
local EARLY_SECONDS = 0.12
local CHANGED_SINCE = "it has changed since"
local DAMAGED_SINCE = "it has been damaged since"
-- Undoing gives back everything that was paid, so it must not be a way around a repair. A little wear from
-- running is fine.
local FORGIVEN_WEAR = 0.1

local BuildService = { Name = "BuildService" }

local history: { [Player]: { Step } } = {}
local nextRepairAt: { [Player]: number } = {}
-- Structures a player placed, was counted for and took back with undo. As many of the next ones do not count.
local uncounted: { [Player]: number } = {}

local function refuse(player: Player, reason: string?)
	NetworkService.notify(player, "Bad", `Can't do that: {reason or "not possible"}`)
end

local function inReach(
	player: Player,
	plotId: number,
	structureId: string,
	x: number,
	y: number,
	z: number,
	rotation: number
): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 or rotation < 0 or rotation > 3 then
		return false
	end
	local frame = PlotSpace.structureFrame(plotId, structureId, x, y, z, rotation)
	local middle = frame.Position + Vector3.new(0, PlotSpace.HALF_CELL_STUDS, 0)
	local distance = (character:GetPivot().Position - middle).Magnitude
	return distance <= BuildConfig.buildReachStuds + REACH_MARGIN_STUDS
end

-- The structure a request is about, if it exists and is close enough.
local function target(player: Player, plotId: number, placementId: number): Placement?
	local placement = PlotService.getPlacement(plotId, placementId)
	if not placement then
		return nil
	end
	if
		not inReach(
			player,
			plotId,
			placement.structureId,
			placement.x,
			placement.y,
			placement.z,
			placement.rotation
		)
	then
		refuse(player, "it is too far away")
		return nil
	end
	return placement
end

local function remember(player: Player, plotId: number, run: () -> string?)
	local contents = PlotService.getContents(plotId)
	if not contents then
		return
	end
	local steps = history[player] or {}
	history[player] = steps
	table.insert(steps, { plotId = plotId, contents = contents, at = os.clock(), run = run })
	if #steps > BuildConfig.undoSteps + EntitlementService.get(player).undoSteps then
		table.remove(steps, 1)
	end
end

-- Whether a structure is still exactly as an action left it. Someone else may have changed it.
local function unchanged(plotId: number, expected: Placement): boolean
	local current = PlotService.getPlacement(plotId, expected.id)
	if not current then
		return false
	end
	for field, value in expected :: any do
		if (current :: any)[field] ~= value then
			return false
		end
	end
	return true
end

-- Whether a structure lost a good part of its durability since it was in `condition`, from 0 to 1.
local function damagedSince(plotId: number, placementId: number, condition: number): boolean
	return PlotService.getCondition(plotId, placementId) < condition - FORGIVEN_WEAR
end

-- Takes back a structure that the player placed and paid `cost` for, or returns why it cannot.
function BuildService.takeBack(
	player: Player,
	plotId: number,
	placement: Placement,
	cost: BuildCost.Cost
): string?
	if not unchanged(plotId, placement) then
		return CHANGED_SINCE
	elseif damagedSince(plotId, placement.id, 1) then
		return DAMAGED_SINCE
	end
	local removed, problem = PlotService.removeStructure(player, plotId, placement.id)
	if not removed then
		return problem or CHANGED_SINCE
	end
	WalletService.grant(player, cost)
	uncounted[player] = (uncounted[player] or 0) + 1
	return nil
end

-- Checks one new structure, builds it and takes the payment. Returns it with what it cost, or nil and
-- the reason. The caller has checked the distance.
function BuildService.build(
	player: Player,
	structureId: string,
	plotId: number,
	x: number,
	y: number,
	z: number,
	rotation: number,
	paint: number
): (Placement?, string?, BuildCost.Cost)
	local structure = BunkerLayout.structure(structureId)
	local owner = PlotService.getOwner(plotId)
	local free: BuildCost.Cost = { cash = 0, materials = {} }
	if not structure or not owner then
		return nil, "no bunker here", free
	end
	-- Checked before anything that says why, so visitors learn only that they may not build.
	if PlotService.canBuild(player, plotId) then
		if not ProgressService.isUnlocked(owner, structureId) then
			return nil, BunkerLayout.lockText(structure), free
		end
		if PlotService.countStructures(plotId) >= ProgressService.getMaxStructures(owner) then
			return nil, "this bunker is full, and needs a higher tier to hold more", free
		end
	end
	if structure.slot == "Body" and RubbleService.isAt(plotId, x, y, z) then
		return nil, "clear the rubble first", free
	end
	local cost = BuildCost.place(structure)
	local missing = WalletService.shortfall(player, cost)
	if missing then
		return nil, missing, free
	end
	local placement, reason = PlotService.placeStructure(
		player,
		plotId,
		structureId,
		x,
		y,
		z,
		rotation,
		{ tier = 1, paint = paint }
	)
	if not placement then
		return nil, reason, free
	end
	WalletService.spend(player, cost)
	local owed = uncounted[player] or 0
	if owed > 0 then
		uncounted[player] = owed - 1
	else
		ProgressService.record(player, "structuresPlaced", 1)
	end
	local more = ProgressService.raise(owner, "mostStructures", PlotService.countStructures(plotId))
	ProgressService.addXp(owner, more * ProgressionConfig.xpPerStructure)
	return placement, nil, cost
end

-- For services that build on their own. `run` puts things back and returns why it could not, or nil.
BuildService.remember = remember

local function onPlace(
	player: Player,
	structureId: string,
	plotId: number,
	x: number,
	y: number,
	z: number,
	rotation: number
)
	if not BunkerLayout.structure(structureId) or not PlotService.getOwner(plotId) then
		return
	end
	if not inReach(player, plotId, structureId, x, y, z, rotation) then
		return refuse(player, "it is too far away")
	end
	local placement, reason, cost =
		BuildService.build(player, structureId, plotId, x, y, z, rotation, 0)
	if not placement then
		return refuse(player, reason)
	end

	remember(player, plotId, function(): string?
		return BuildService.takeBack(player, plotId, placement, cost)
	end)
end

local function onMove(
	player: Player,
	plotId: number,
	placementId: number,
	x: number,
	y: number,
	z: number,
	rotation: number
)
	local placement = target(player, plotId, placementId)
	if not placement then
		return
	end
	if not inReach(player, plotId, placement.structureId, x, y, z, rotation) then
		return refuse(player, "it is too far away")
	end
	local before, reason = PlotService.moveStructure(player, plotId, placementId, x, y, z, rotation)
	local after = PlotService.getPlacement(plotId, placementId)
	if not before or not after then
		return refuse(player, reason)
	end

	remember(player, plotId, function(): string?
		if not unchanged(plotId, after) then
			return CHANGED_SINCE
		end
		local _, problem = PlotService.moveStructure(
			player,
			plotId,
			placementId,
			before.x,
			before.y,
			before.z,
			before.rotation
		)
		return problem
	end)
end

local function onSell(player: Player, plotId: number, placementId: number)
	local owner = PlotService.getOwner(plotId)
	if not owner or not target(player, plotId, placementId) then
		return
	end
	local worn = PlotService.getWear(plotId, placementId)
	local removed, reason = PlotService.removeStructure(player, plotId, placementId)
	if not removed then
		return refuse(player, reason)
	end
	-- The money goes to the owner, so a helper gains nothing by selling somebody else's bunker.
	local structure = assert(BunkerLayout.structure(removed.structureId))
	local refund = BuildCost.refund(structure, removed.tier)
	WalletService.grant(owner, refund)
	NetworkService.notify(player, "Good", `Sold {structure.displayName} for ${refund.cash}`)

	remember(player, plotId, function(): string?
		local missing = WalletService.shortfall(owner, refund)
		if missing then
			return missing
		elseif PlotService.countStructures(plotId) >= ProgressService.getMaxStructures(owner) then
			return "this bunker is full by now"
		end
		local restored, problem = PlotService.placeStructure(
			player,
			plotId,
			removed.structureId,
			removed.x,
			removed.y,
			removed.z,
			removed.rotation,
			{ id = removed.id, tier = removed.tier, paint = removed.paint }
		)
		if not restored then
			return problem
		end
		-- Selling and undoing must not be a free repair.
		PlotService.damageStructure(plotId, restored.id, worn)
		WalletService.spend(owner, refund)
		return nil
	end)
end

-- Upgrades and paint both change only the look and strength of a structure in place.
local function restyle(
	player: Player,
	plotId: number,
	placement: Placement,
	tier: number,
	paint: number,
	cost: BuildCost.Cost
)
	local missing = WalletService.shortfall(player, cost)
	if missing then
		return refuse(player, missing)
	end
	local before, reason = PlotService.restyleStructure(player, plotId, placement.id, tier, paint)
	local after = PlotService.getPlacement(plotId, placement.id)
	if not before or not after then
		return refuse(player, reason)
	end
	WalletService.spend(player, cost)
	local condition = PlotService.getCondition(plotId, placement.id)

	remember(player, plotId, function(): string?
		if not unchanged(plotId, after) then
			return CHANGED_SINCE
		elseif cost.cash > 0 and damagedSince(plotId, placement.id, condition) then
			return DAMAGED_SINCE
		end
		local undone, problem =
			PlotService.restyleStructure(player, plotId, placement.id, before.tier, before.paint)
		if not undone then
			return problem
		end
		WalletService.grant(player, cost)
		return nil
	end)
end

local function onUpgrade(player: Player, plotId: number, placementId: number)
	local placement = target(player, plotId, placementId)
	if not placement then
		return
	end
	local structure = assert(BunkerLayout.structure(placement.structureId))
	local cost = BuildCost.upgrade(structure, placement.tier)
	if not cost then
		return refuse(player, "it cannot be upgraded further")
	end
	restyle(player, plotId, placement, placement.tier + 1, placement.paint, cost)
	local after = PlotService.getPlacement(plotId, placementId)
	local owner = PlotService.getOwner(plotId)
	if structure.hasMarks and owner and after and after.tier > placement.tier then
		-- The best so far, because an upgrade can be undone.
		ProgressService.raise(owner, "bestMachine", after.tier)
	end
end

local function onPaint(player: Player, plotId: number, placementId: number, paint: number)
	local placement = target(player, plotId, placementId)
	for _, entry in PaintCatalog do
		if entry.code == paint and entry.isExtra and not EntitlementService.get(player).paints then
			return refuse(player, "that color comes with the Advanced Builder pass")
		end
	end
	if placement and placement.paint ~= paint then
		restyle(player, plotId, placement, placement.tier, paint, { cash = 0, materials = {} })
	end
end

-- One swing of a repair tool.
local function onRepair(player: Player, plotId: number, placementId: number)
	local entry, power = ToolService.held(player, "Repair")
	local now = os.clock()
	local readyAt = nextRepairAt[player] or 0
	if not entry or now < readyAt - EARLY_SECONDS or not target(player, plotId, placementId) then
		return
	end
	local mended, reason = PlotService.repairStructure(player, plotId, placementId, power)
	if not mended then
		return refuse(player, reason)
	end
	ProgressService.record(player, "repairs", mended)
	nextRepairAt[player] = math.max(now, readyAt) + entry.cooldownSeconds
end

-- Pays to mend the player's whole bunker at once, from anywhere, except while a disaster is on.
local function onRepairAll(player: Player)
	local plotId = PlotService.getPlotId(player)
	if not plotId then
		return
	end
	if DisasterState.phase() == "Active" then
		return refuse(player, "wait until the disaster is over, or use a Repair Wrench")
	end
	local price, count = PlotService.getRepairPrice(plotId)
	if count == 0 then
		return refuse(player, "nothing to repair")
	end
	local cost = { cash = price, materials = {} }
	local missing = WalletService.shortfall(player, cost)
	if missing then
		return refuse(player, missing)
	end
	local ok, reason = PlotService.repairAll(player, plotId)
	if not ok then
		return refuse(player, reason)
	end
	WalletService.spend(player, cost)
	NetworkService.notify(player, "Good", `Repaired {count} structures for ${price}`)
end

-- Spends a repair kit instead of cash. As for cash, not while a disaster is on.
local function onUseRepairKit(player: Player)
	local plotId = PlotService.getPlotId(player)
	if not plotId then
		return
	end
	if DisasterState.phase() == "Active" then
		return refuse(player, "wait until the disaster is over, or use a Repair Wrench")
	end
	local _, count = PlotService.getRepairPrice(plotId)
	if count == 0 then
		return refuse(player, "nothing to repair")
	end
	if not WalletService.addRepairKits(player, -1) then
		return refuse(player, "you have no repair kit")
	end
	local ok, reason = PlotService.repairAll(player, plotId)
	if not ok then
		WalletService.addRepairKits(player, 1)
		return refuse(player, reason)
	end
	NetworkService.notify(player, "Good", `Your repair kit mended {count} structures`)
end

local function onUndo(player: Player)
	local steps = history[player]
	local step = if steps then table.remove(steps) else nil
	local seconds = BuildConfig.undoSeconds + EntitlementService.get(player).undoSeconds
	if not step or os.clock() - step.at > seconds then
		history[player] = nil
		return NetworkService.notify(player, "Bad", "Nothing to undo")
	end
	-- Another player may own the plot by now, or the owner may have opened another bunker.
	if PlotService.getContents(step.plotId) ~= step.contents then
		return refuse(player, CHANGED_SINCE)
	end
	local problem = step.run()
	if problem then
		return refuse(player, problem)
	end
	NetworkService.notify(player, "Good", "Undone")
end

function BuildService.Init()
	NetworkService.bind("PlaceStructure", onPlace)
	NetworkService.bind("MoveStructure", onMove)
	NetworkService.bind("SellStructure", onSell)
	NetworkService.bind("UpgradeStructure", onUpgrade)
	NetworkService.bind("PaintStructure", onPaint)
	NetworkService.bind("UndoBuild", onUndo)
	NetworkService.bind("RepairStructure", onRepair)
	NetworkService.bind("RepairAll", onRepairAll)
	NetworkService.bind("UseRepairKit", onUseRepairKit)
	NetworkService.bind("ToggleDoor", function(player: Player, plotId: number, placementId: number)
		if
			not target(player, plotId, placementId)
			or not PlotService.toggleDoor(plotId, placementId)
		then
			return
		end
		-- A guest may walk out in the middle of a disaster, but cannot leave the owner's door open.
		local phase = DisasterState.phase()
		if
			(phase == "Preparation" or phase == "Active")
			and not PlotService.canBuild(player, plotId)
			and PlotService.isDoorOpen(plotId, placementId)
		then
			local contents = PlotService.getContents(plotId)
			task.delay(BuildConfig.guestDoorSeconds, function()
				if
					PlotService.getContents(plotId) == contents
					and PlotService.isDoorOpen(plotId, placementId)
				then
					PlotService.toggleDoor(plotId, placementId)
				end
			end)
		end
	end)
end

function BuildService.Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		history[player] = nil
		nextRepairAt[player] = nil
		uncounted[player] = nil
	end)
end

return BuildService
