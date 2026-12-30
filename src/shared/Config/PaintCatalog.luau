--!strict
-- Colors a player can paint with. Saved bunkers store `code`, so a code is permanent. Codes go from
-- 1 to 31, and 0 means unpainted.

export type Paint = {
	code: number,
	displayName: string,
	colorHex: string,
	isExtra: boolean?, -- Needs a pass that gives the extra paints.
}

local paints: { Paint } = {
	{ code = 1, displayName = "Cream", colorHex = "#F3E3C7" },
	{ code = 2, displayName = "Slate", colorHex = "#56636F" },
	{ code = 3, displayName = "Brick", colorHex = "#C4553B" },
	{ code = 4, displayName = "Orange", colorHex = "#F08A2C" },
	{ code = 5, displayName = "Mustard", colorHex = "#F2C84B" },
	{ code = 6, displayName = "Moss", colorHex = "#6FA04C" },
	{ code = 7, displayName = "Teal", colorHex = "#2F8F8B" },
	{ code = 8, displayName = "Denim", colorHex = "#4C6FA8" },
	{ code = 9, displayName = "Plum", colorHex = "#8E6BD9" },
	{ code = 10, displayName = "Rose", colorHex = "#E58BA5" },
	{ code = 11, displayName = "Midnight", colorHex = "#2B3350", isExtra = true },
	{ code = 12, displayName = "Lagoon", colorHex = "#3FC1C9", isExtra = true },
	{ code = 13, displayName = "Lime", colorHex = "#B5D94C", isExtra = true },
	{ code = 14, displayName = "Coral", colorHex = "#FF7F66", isExtra = true },
	{ code = 15, displayName = "Lavender", colorHex = "#C3B1F0", isExtra = true },
	{ code = 16, displayName = "Old gold", colorHex = "#C9982E", isExtra = true },
}

return paints
