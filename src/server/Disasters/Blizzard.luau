--!strict
-- Everyone slowly freezes. Doors, heaters, depth and company keep them warm. Clients read the Warmth
-- attribute on their player, from 100 to 0.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DisasterRules = require(ReplicatedStorage.Shared.Util.DisasterRules)
local Context = require(script.Parent.Context)

local WARM = 100

local Blizzard = {}

local warmth: { [Player]: number } = {}
local frostDue: (number) -> boolean

function Blizzard.Start(context: Context.Context)
	table.clear(warmth)
	frostDue = Context.timer(context.tuning.frostEverySeconds)
end

local function frost(context: Context.Context)
	for _, bunker in context.bunkers() do
		for _, placement in bunker.placements do
			if bunker.report.heatAt(placement.x, placement.y, placement.z) == 0 then
				context.damage(bunker, placement, context.tuning.frostDamage)
			end
		end
	end
end

function Blizzard.Step(context: Context.Context, deltaTime: number)
	local tuning = context.tuning
	local survivors = context.survivors()
	for _, survivor in survivors do
		local companions = 0
		for _, other in survivors do
			local distance = (other.position - survivor.position).Magnitude
			if other.player ~= survivor.player and distance <= tuning.companionStuds then
				companions += 1
			end
		end
		local chill = if survivor.shelter == "Surface"
			then tuning.surfaceChill
			elseif survivor.shelter == "Exposed" then tuning.exposedChill
			else tuning.sealedChill
		local cell, report = survivor.cell, survivor.report
		local change = DisasterRules.warmthChange(
			tuning,
			chill * survivor.difficulty,
			if cell then cell.Y + 1 else 0,
			if cell and report then report.heatAt(cell.X, cell.Y, cell.Z) else 0,
			companions
		)
		local now = math.clamp((warmth[survivor.player] or WARM) + change * deltaTime, 0, WARM)
		warmth[survivor.player] = now
		survivor.player:SetAttribute("Warmth", math.ceil(now))
		if now <= 0 then
			context.hurt(survivor, tuning.frozenDamagePerSecond * deltaTime)
		end
	end
	for _, bunker in context.bunkers() do
		context.strain(bunker, tuning.bunkerChill, 1)
	end
	if frostDue(deltaTime) then
		frost(context)
	end
end

function Blizzard.Recover(_context: Context.Context, _share: number)
	for player in warmth do
		player:SetAttribute("Warmth", nil)
	end
	table.clear(warmth)
end

function Blizzard.Finish(context: Context.Context)
	Blizzard.Recover(context, 1)
end

return Blizzard
