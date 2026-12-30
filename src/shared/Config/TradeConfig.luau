--!strict
-- Limits on trading between players. Only materials can be traded. Cash cannot, because it would let
-- second accounts feed one player.

return table.freeze({
	reachStuds = 40,
	minLevel = 3,
	-- The most of one material on one side.
	mostOfOne = 200,
	-- After any change, both must wait this long before they can agree, so nobody is caught by a last
	-- second switch.
	settleSeconds = 3,
	-- A trade nobody touches ends.
	idleSeconds = 180,
})
