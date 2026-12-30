--!strict
-- The questions that a disaster's checklist can ask about a bunker. DisasterCatalog names them by id
-- and gives each its own words.

local BunkerSystems = require("./BunkerSystems")

-- The layers a meteor shakes, and how much of them needs a ceiling.
local TOP_LAYERS = 3
local COVERED_SHARE = 0.6

local checks: { [string]: (report: BunkerSystems.Report) -> boolean } = {
	Sealed = function(report)
		return report.sealedCells > 1 -- The door itself is one.
	end,
	Surge = function(report)
		return report.surgeProtection >= #report.machines
	end,
	Drainage = function(report)
		return report.drainage > 0
	end,
	Heat = function(report)
		return report.heaters > 0
	end,
	Supports = function(report)
		return #report.looseCells() == 0
	end,
	Undamaged = function(report)
		return report.broken == 0
	end,
	Deep = function(report)
		return report.deepestLayer >= TOP_LAYERS
	end,
	Ceilings = function(report)
		return report.ceilingShare(TOP_LAYERS) >= COVERED_SHARE
	end,
}

return checks
