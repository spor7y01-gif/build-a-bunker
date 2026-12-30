--!strict
-- How every tool gets better when it is upgraded. ToolCatalog holds what differs between tools.

return table.freeze({
	maxLevel = 5,
	-- Each level above the first adds this share of the tool's own power.
	powerPerLevel = 0.25,
	-- Each upgrade costs this many times the one before.
	priceGrowth = 1.8,
	-- Scrap for the first upgrade, and for each one after it on top of the last.
	scrapPerLevel = 2,
})
