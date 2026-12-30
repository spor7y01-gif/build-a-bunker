--!strict
-- A set of grid cell indices stored as bits. It serializes to a hex string, because data stores
-- hold JSON and one bit per cell keeps a fully excavated plot at about 2 KB.

export type CellSet = {
	has: (index: number) -> boolean,
	add: (index: number) -> (),
	serialize: () -> string,
}

local CellSet = {}

-- Returns nil when `serialized` is not a valid set for this cell count.
function CellSet.new(cellCount: number, serialized: string?): CellSet?
	local byteCount = math.ceil(cellCount / 8)
	local bits = buffer.create(byteCount)

	if serialized and serialized ~= "" then
		if #serialized ~= byteCount * 2 or string.find(serialized, "[^0-9a-f]") then
			return nil
		end
		for offset = 0, byteCount - 1 do
			local pair = string.sub(serialized, offset * 2 + 1, offset * 2 + 2)
			buffer.writeu8(bits, offset, tonumber(pair, 16) :: number)
		end
	end

	local function has(index: number): boolean
		assert(index >= 0 and index < cellCount, "index is outside the set")
		return bit32.btest(buffer.readu8(bits, index // 8), bit32.lshift(1, index % 8))
	end

	local function add(index: number)
		assert(index >= 0 and index < cellCount, "index is outside the set")
		local offset = index // 8
		local value = bit32.bor(buffer.readu8(bits, offset), bit32.lshift(1, index % 8))
		buffer.writeu8(bits, offset, value)
	end

	local function serialize(): string
		local pieces = table.create(byteCount)
		for offset = 0, byteCount - 1 do
			table.insert(pieces, string.format("%02x", buffer.readu8(bits, offset)))
		end
		return table.concat(pieces)
	end

	return { has = has, add = add, serialize = serialize }
end

return CellSet
