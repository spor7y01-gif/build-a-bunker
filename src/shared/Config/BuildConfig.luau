--!strict
-- Tuning for digging and building. Prices of single items are in StructureCatalog.

return table.freeze({
	-- From a character to the nearest side of the cell.
	digReachStuds = 11,
	-- From a character to the middle of the structure.
	buildReachStuds = 40,

	-- A door that a guest opens during a disaster shuts again after this.
	guestDoorSeconds = 4,

	-- Share of the price and materials returned when a structure is sold.
	refundRate = 0.75,
	undoSteps = 20,
	undoSeconds = 180,

	-- Each structure is up to 32 parts, so this bounds what one bunker costs to draw. A bunker's tier
	-- may allow fewer.
	maxStructures = 600,

	pickupReachStuds = 12,
	maxPickups = 24, -- Per plot. The oldest disappears first.
})
