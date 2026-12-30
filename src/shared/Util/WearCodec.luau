--!strict
-- Turns the damage in a bunker into short text for saving, and back. Each entry is a structure's
-- position in the saved layout and the durability it has lost: "3:12,7:40".

local WearCodec = {}

-- `ids` is the order in which the layout is saved.
function WearCodec.encode(ids: { number }, wear: { [number]: number }): string
	local pieces: { string } = {}
	for position, id in ids do
		local lost = wear[id]
		if lost and lost >= 0.5 then
			table.insert(pieces, `{position}:{math.round(lost)}`)
		end
	end
	return table.concat(pieces, ",")
end

-- By position. Anything unreadable counts as undamaged, because damage must never keep a player from
-- their bunker.
function WearCodec.decode(text: any): { [number]: number }
	local wear: { [number]: number } = {}
	if type(text) == "string" then
		for position, lost in string.gmatch(text, "(%d+):(%d+)") do
			wear[tonumber(position) :: number] = tonumber(lost)
		end
	end
	return wear
end

return WearCodec
