--!strict
-- How large the interface is drawn. Screens are laid out in their own units, which are pixels on a phone
-- or a small laptop, and this says how many real pixels one unit is.

local InterfaceScale = {}

-- A screen this large is drawn at a scale of 1.
local BASE_WIDTH, BASE_HEIGHT = 1500, 840
local MOST = 3
-- Seen from a couch.
local TEN_FOOT_FACTOR = 1.2
-- Whatever a player chooses, this much room is left, or menus would not fit.
local LEAST_WIDTH, LEAST_HEIGHT = 330, 290
-- Televisions may cut off the edges.
local TEN_FOOT_MARGIN = 0.05
-- Below this width, in units, screens stack what they would put side by side.
local COMPACT_BELOW = 620

function InterfaceScale.factor(
	width: number,
	height: number,
	tenFoot: boolean,
	preference: number
): number
	if width <= 0 or height <= 0 then
		return 1
	end
	local base = math.clamp(math.min(width / BASE_WIDTH, height / BASE_HEIGHT), 1, MOST)
	local wanted = base * preference * (if tenFoot then TEN_FOOT_FACTOR else 1)
	local most = math.min(width / LEAST_WIDTH, height / LEAST_HEIGHT)
	return math.min(wanted, math.max(most, 0.5))
end

function InterfaceScale.margin(tenFoot: boolean): number
	return if tenFoot then TEN_FOOT_MARGIN else 0
end

function InterfaceScale.isCompact(widthInUnits: number): boolean
	return widthInUnits < COMPACT_BELOW
end

return InterfaceScale
