--!strict
-- Meteors hit the surface. One that lands on a plot shakes the layers below it, unless there are good
-- ceilings, and some leave pieces worth collecting afterwards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Grid = require(ReplicatedStorage.Shared.Util.Grid)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local LootService = require(script.Parent.Parent.Services.LootService)
local Context = require(script.Parent.Context)
local Targets = require(script.Parent.Targets)

-- Just below the lawn, to find the cell under a place that was hit.
local BELOW_LAWN = Vector3.new(0, -4, 0)

local MeteorShower = {}

local impactDue: (number) -> boolean

function MeteorShower.Start(context: Context.Context)
	impactDue = Context.timer(context.tuning.impactEverySeconds)
end

-- Over a random dug cell of a random bunker, so that every hit on a plot matters.
local function overBunker(context: Context.Context): Vector3?
	local bunkers = context.bunkers()
	if #bunkers == 0 or context.random:NextNumber() > context.tuning.impactAtPlotChance then
		return nil
	end
	local bunker = bunkers[context.random:NextInteger(1, #bunkers)]
	local size = GameConfig.plotCells
	local x, z =
		context.random:NextInteger(0, size.x - 1), context.random:NextInteger(0, size.z - 1)
	if #bunker.placements > 0 then
		local placement = bunker.placements[context.random:NextInteger(1, #bunker.placements)]
		x, z = placement.x, placement.z
	end
	return PlotSpace.cellFrame(bunker.plotId, x, 0, z).Position * Vector3.new(1, 0, 1)
end

-- What is left of a hit in a cell: less with every layer, and less under strong ceilings.
local function shareAt(
	context: Context.Context,
	bunker: Context.Bunker,
	hit: Vector3,
	cell: Vector3
)
	local tuning = context.tuning
	if
		cell.Y >= tuning.shockLayers
		or math.abs(cell.X - hit.X) > tuning.shockReachCells
		or math.abs(cell.Z - hit.Z) > tuning.shockReachCells
		or not Grid.contains(GameConfig.plotCells, cell.X, cell.Y, cell.Z)
	then
		return 0
	end
	local tier = bunker.report.ceilingTier(cell.X, cell.Y, cell.Z)
	return (1 - cell.Y / tuning.shockLayers) / (1 + tier)
end

local function shakeBunker(context: Context.Context, position: Vector3)
	local tuning = context.tuning
	local plotId, hit = PlotSpace.locate(position + BELOW_LAWN)
	if not plotId or not hit then
		return
	end
	for _, bunker in context.bunkers() do
		if bunker.plotId ~= plotId then
			continue
		end
		for _, placement in bunker.placements do
			local cell = Vector3.new(placement.x, placement.y, placement.z)
			local share = shareAt(context, bunker, hit, cell)
			if share > 0 then
				context.damage(bunker, placement, tuning.shockDamage * share)
			end
		end
		for _, survivor in context.survivors() do
			if survivor.plotId == plotId and survivor.cell then
				local share = shareAt(context, bunker, hit, survivor.cell)
				context.hurt(survivor, tuning.shockPlayerDamage * share)
			end
		end
	end
end

function MeteorShower.Step(context: Context.Context, deltaTime: number)
	for _, bunker in context.bunkers() do
		context.strain(bunker, 0, context.tuning.dustyAirShare)
	end
	if not impactDue(deltaTime) then
		return
	end
	local tuning = context.tuning
	local position = Targets.near(context, tuning.impactAtPlayerChance, tuning.impactRadiusStuds)
		or overBunker(context)
		or Targets.anywhere(context)
	context.strike({
		style = "Meteor",
		position = position,
		radius = tuning.impactRadiusStuds,
		warningSeconds = tuning.impactWarningSeconds,
		damage = tuning.impactDamage,
		landed = function()
			shakeBunker(context, position)
			LootService.drop("GlowCrystal", position, tuning.mostFragments)
		end,
	})
end

function MeteorShower.Recover(_context: Context.Context, _share: number) end

function MeteorShower.Finish(_context: Context.Context)
	LootService.clear()
end

return MeteorShower
