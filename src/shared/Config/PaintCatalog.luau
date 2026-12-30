--!strict
-- Colors a player can paint with. Saved bunkers store `code`, so a code is permanent. Codes go from
-- 1 to 31, and 0 means unpainted.

export type Paint = { code: number, displayName: string, colorHex: string }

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
}

return paints
