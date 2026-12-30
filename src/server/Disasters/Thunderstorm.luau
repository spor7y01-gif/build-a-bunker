--!strict
-- Lightning chases people on the surface, and surges run through machines without a Fuse Box and cut the
-- power for a moment.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Context = require(script.Parent.Context)
local Targets = require(script.Parent.Targets)

local Thunderstorm = {}

local strikeDue: (number) -> boolean
local surgeDue: (number) -> boolean

function Thunderstorm.Start(context: Context.Context)
	strikeDue = Context.timer(context.tuning.strikeEverySeconds)
	surgeDue = Context.timer(context.tuning.surgeEverySeconds, 6)
end

local function surge(context: Context.Context)
	for _, bunker in context.bunkers() do
		local machines: { [number]: boolean } = {}
		for _, id in bunker.report.machines do
			machines[id] = true
		end
		local exposed: { number } = {}
		for index, placement in bunker.placements do
			if machines[placement.id] then
				table.insert(exposed, index)
			end
		end
		-- Each Fuse Box takes the surge for some of them. Which ones is chance.
		context.random:Shuffle(exposed)
		if #exposed > bunker.report.surgeProtection then
			context.trip(bunker, context.tuning.powerCutSeconds)
		end
		for order, index in exposed do
			if order > bunker.report.surgeProtection then
				local placement = bunker.placements[index]
				context.damage(bunker, placement, context.tuning.surgeDamage)
				context.show(
					"Spark",
					PlotSpace.cellFrame(bunker.plotId, placement.x, placement.y, placement.z).Position
				)
			end
		end
	end
end

function Thunderstorm.Step(context: Context.Context, deltaTime: number)
	local tuning = context.tuning
	if strikeDue(deltaTime) then
		context.strike({
			style = "Lightning",
			position = Targets.near(context, tuning.strikeAtPlayerChance, tuning.strikeRadiusStuds)
				or Targets.anywhere(context),
			radius = tuning.strikeRadiusStuds,
			warningSeconds = tuning.strikeWarningSeconds,
			damage = tuning.strikeDamage,
		})
	end
	if surgeDue(deltaTime) then
		surge(context)
	end
end

function Thunderstorm.Recover(_context: Context.Context, _share: number) end

function Thunderstorm.Finish(_context: Context.Context) end

return Thunderstorm
