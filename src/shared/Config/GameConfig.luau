--!strict
-- Values that shape the whole game. Item statistics belong in the catalogs beside this file.

return table.freeze({
	cellSizeStuds = 8,

	-- Changing plotCells makes saved excavation data unreadable, so it needs a schema migration.
	plotCells = table.freeze({ x = 16, y = 32, z = 16 }),

	startingCash = 50,
	startingToolId = "RustyShovel",
	backpackCapacity = 20,

	-- Free rock and dirt cells that one unsupported ceiling can span before it needs a pillar.
	maxUnsupportedSpan = 4,

	disasterIntervalSeconds = table.freeze({ min = 360, max = 540 }),
	newPlayerDisasterGraceSeconds = 600,
})
