--!strict
-- Shocks crack structures and bring rock down from ceilings that are bare or too wide.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local Grid = require(ReplicatedStorage.Shared.Util.Grid)
local PlotService = require(script.Parent.Parent.Services.PlotService)
local Context = require(script.Parent.Context)

local FLAT = Vector3.new(1, 0, 1)
local FIRST_SHOCK_SECONDS = 2

local Earthquake = {}

local shockDue: (number) -> boolean

local isStairs: { [number]: boolean } = {}
for _, cell in WorldConfig.noBuildCells do
	isStairs[Grid.toIndex(GameConfig.plotCells, cell.x, cell.y, cell.z)] = true
end

function Earthquake.Start(context: Context.Context)
	shockDue = Context.timer(context.tuning.shockEverySeconds, FIRST_SHOCK_SECONDS)
end

-- Whether rock can come down in a cell. A ceiling panel holds it, unless the span is too wide.
local function canFall(bunker: Context.Bunker, x: number, y: number, z: number): boolean
	if
		not PlotService.isOpen(bunker.plotId, x, y, z)
		or PlotService.isOpen(bunker.plotId, x, y - 1, z)
		or isStairs[Grid.toIndex(GameConfig.plotCells, x, y, z)]
	then
		return false
	end
	return bunker.report.ceilingTier(x, y, z) == 0 or not bunker.report.isSupported(x, y, z)
end

local function shockBunker(context: Context.Context, bunker: Context.Bunker)
	local tuning = context.tuning
	for _, placement in bunker.placements do
		if context.random:NextNumber() < tuning.shockShare then
			context.damage(bunker, placement, tuning.shockDamage)
		end
	end
	local loose = table.clone(bunker.report.looseCells())
	context.random:Shuffle(loose)
	for i = 1, math.min(#loose, tuning.looseFallsPerShock) do
		local x, y, z = Grid.fromIndex(GameConfig.plotCells, loose[i])
		context.dropRock(
			bunker,
			Vector3.new(x, y, z),
			tuning.fallWarningSeconds,
			tuning.looseFallDamage
		)
	end
end

local function shock(context: Context.Context)
	local tuning = context.tuning
	context.show("Shake", tuning.shockShake, tuning.shockSeconds)

	local byPlot: { [number]: Context.Bunker } = {}
	for _, bunker in context.bunkers() do
		byPlot[bunker.plotId] = bunker
		shockBunker(context, bunker)
	end

	for _, survivor in context.survivors() do
		local cell = survivor.cell
		if not cell then
			for _ = 1, tuning.surfaceCracksPerPlayer do
				context.strike({
					style = "Crack",
					position = survivor.position * FLAT,
					radius = tuning.crackRadiusStuds,
					warningSeconds = tuning.fallWarningSeconds,
					damage = tuning.crackDamage,
				})
			end
			continue
		end
		local bunker = byPlot[survivor.plotId or 0]
		if not bunker then
			continue
		end
		local near: { Vector3 } = {}
		for x = cell.X - 1, cell.X + 1 do
			for z = cell.Z - 1, cell.Z + 1 do
				if canFall(bunker, x, cell.Y, z) then
					table.insert(near, Vector3.new(x, cell.Y, z))
				end
			end
		end
		context.random:Shuffle(near)
		for i = 1, math.min(#near, tuning.fallsPerPlayer) do
			context.dropRock(bunker, near[i], tuning.fallWarningSeconds, tuning.fallDamage)
		end
	end
end

function Earthquake.Step(context: Context.Context, deltaTime: number)
	if shockDue(deltaTime) then
		shock(context)
	end
end

function Earthquake.Recover(_context: Context.Context, _share: number) end

function Earthquake.Finish(_context: Context.Context) end

return Earthquake
