--!strict
-- Where things that fall from the sky come down.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local Context = require(script.Parent.Context)

local FLAT = Vector3.new(1, 0, 1)

local Targets = {}

-- Close to someone on the surface, with this chance. Nil otherwise, or when nobody is up there.
function Targets.near(context: Context.Context, chance: number, spreadStuds: number): Vector3?
	if context.random:NextNumber() > chance then
		return nil
	end
	local outside: { Vector3 } = {}
	for _, survivor in context.survivors() do
		if survivor.shelter == "Surface" then
			table.insert(outside, survivor.position)
		end
	end
	if #outside == 0 then
		return nil
	end
	local offset = Vector3.new(
		context.random:NextNumber(-1, 1),
		0,
		context.random:NextNumber(-1, 1)
	) * spreadStuds / 2
	return outside[context.random:NextInteger(1, #outside)] * FLAT + offset
end

function Targets.anywhere(context: Context.Context): Vector3
	local half = WorldConfig.playAreaHalfStuds
	return Vector3.new(
		context.random:NextNumber(-half, half),
		0,
		context.random:NextNumber(-half, half)
	)
end

return Targets
