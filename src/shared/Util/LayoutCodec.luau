--!strict
-- Packs a bunker's structures into a short string of plain characters, because data stores hold
-- JSON. The format is "1|<structure ids, separated by commas>|<records>". Each record is 30 bits
-- in five characters: 8 for the position in the id list, 13 for the cell, 2 for the rotation, 2 for
-- the tier and 5 for the paint. A new format needs a new first character, and must keep reading "1".

export type Record = {
	structureId: string,
	cell: number, -- Index from Grid.toIndex for the corner with the lowest x, y and z.
	rotation: number, -- Quarter turns, 0 to 3.
	tier: number, -- Position in TierCatalog, 1 to 4.
	paint: number, -- Code from PaintCatalog, or 0.
}

local FORMAT = "1"
local DIGITS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local CHARS_PER_RECORD = 5

local valueOf: { [string]: number } = {}
for i = 1, #DIGITS do
	valueOf[string.sub(DIGITS, i, i)] = i - 1
end

local LayoutCodec = {}

function LayoutCodec.encode(records: { Record }): string
	local ids: { string } = {}
	local positions: { [string]: number } = {}
	local pieces: { string } = {}
	for _, record in records do
		local position = positions[record.structureId]
		if not position then
			position = #ids
			assert(position < 256, "too many kinds of structure")
			positions[record.structureId] = position
			table.insert(ids, record.structureId)
		end
		assert(record.cell >= 0 and record.cell < 8192, "cell does not fit the format")
		assert(record.tier >= 1 and record.tier <= 4, "tier does not fit the format")
		assert(record.paint >= 0 and record.paint < 32, "paint does not fit the format")

		local value = position
		value = value * 8192 + record.cell
		value = value * 4 + record.rotation
		value = value * 4 + record.tier - 1
		value = value * 32 + record.paint
		local text = ""
		for _ = 1, CHARS_PER_RECORD do
			local digit = value % 64
			text = string.sub(DIGITS, digit + 1, digit + 1) .. text
			value //= 64
		end
		table.insert(pieces, text)
	end
	return `{FORMAT}|{table.concat(ids, ",")}|{table.concat(pieces)}`
end

-- Returns nil and a reason when the text is damaged or from a newer format. The caller must then
-- leave the save alone.
function LayoutCodec.decode(text: string): ({ Record }?, string?)
	local format, idList, body = string.match(text, "^(%w+)|([%w,]*)|([%w%-_]*)$")
	if not format or not idList or not body then
		return nil, "the layout is damaged"
	end
	if format ~= FORMAT then
		return nil, `the layout has unknown format "{format}"`
	end
	if #body % CHARS_PER_RECORD ~= 0 then
		return nil, "the layout is cut short"
	end
	local ids = string.split(idList, ",")

	local records: { Record } = {}
	for start = 1, #body, CHARS_PER_RECORD do
		local value = 0
		for i = start, start + CHARS_PER_RECORD - 1 do
			value = value * 64 + valueOf[string.sub(body, i, i)]
		end
		local paint = value % 32
		value //= 32
		local tier = value % 4 + 1
		value //= 4
		local rotation = value % 4
		value //= 4
		local cell = value % 8192
		local structureId = ids[value // 8192 + 1]
		if not structureId or structureId == "" then
			return nil, "the layout names no structure"
		end
		table.insert(records, {
			structureId = structureId,
			cell = cell,
			rotation = rotation,
			tier = tier,
			paint = paint,
		})
	end
	return records, nil
end

return LayoutCodec
