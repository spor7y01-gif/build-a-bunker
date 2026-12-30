--!strict
-- The look of the whole interface: colors, text sizes, spacing, corners and timing. Screens take these by
-- name and hold no values of their own. tests/specs/Interface.luau checks that text can be read on what
-- is behind it.

return table.freeze({
	color = table.freeze({
		-- Surfaces, from back to front.
		sunken = "#191C22", -- Tracks and text boxes.
		surface = "#262B34", -- Windows.
		raised = "#363E4A", -- Cards and rows on a window.
		line = "#5A6472",

		text = "#FFF4DC",
		muted = "#C5CBD3",
		heading = "#FFD98A",
		-- On every bright button.
		onBright = "#23272F",

		-- Buttons. One accent for each screen's main action.
		accent = "#F5B82E",
		positive = "#79C94F",
		neutral = "#A9B4BD",
		quiet = "#FFF4DC",
		disabled = "#8C97A3",

		-- How something is doing. Always beside words, because not everyone can tell them apart.
		good = "#8FE08A",
		warn = "#FFD36B",
		bad = "#FF9C8F",
		info = "#8CD0F5",
		badFill = "#8C2F2A",
	}),

	rarity = table.freeze({
		Common = "#D3DAE2",
		Uncommon = "#8FE08A",
		Rare = "#8CD0F5",
		Epic = "#D9B0FF",
	}),

	text = table.freeze({
		small = 14,
		body = 16,
		label = 17,
		heading = 19,
		title = 23,
		display = 44,
	}),
	-- Nothing that must be read is smaller than this.
	smallestText = 13,

	space = table.freeze({ tiny = 4, small = 6, medium = 10, large = 16 }),
	corner = table.freeze({ small = 6, medium = 10, large = 14 }),

	-- The least a finger can hit.
	tapSize = 44,

	seconds = table.freeze({ quick = 0.12, normal = 0.2, tooltipDelay = 0.4, message = 3 }),

	-- Share of the background that shows through a panel in play.
	panelTransparency = 0.12,
	windowTransparency = 0.03,
})
