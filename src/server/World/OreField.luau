--!strict
-- Works out what fills each cell from a bunker's secret seed. The result never changes for a seed,
-- so it is not saved. Changing the maths moves the ore in every existing bunker.

type Material = {
	id: string,
	minLayer: number,
	kind: "base" | "ore" | "made",
	oreChance: number,
}

local OreField = {}

local function multiply(a: number, b: number): number
	-- Done in halves, because the full product does not fit a double exactly.
	local high, low = a // 65536, a % 65536
	return ((high * b % 65536) * 65536 + low * b) % 4294967296
end

-- An even spread from 0 up to 1 for each seed and cell.
local function roll(seed: number, index: number): number
	local value = bit32.bxor(seed, multiply(index + 1, 0x9E3779B1))
	value = multiply(bit32.bxor(value, bit32.rshift(value, 16)), 0x85EBCA6B)
	value = multiply(bit32.bxor(value, bit32.rshift(value, 13)), 0xC2B2AE35)
	value = bit32.bxor(value, bit32.rshift(value, 16))
	return value / 4294967296
end

-- The rock that a layer is made of, without ore.
function OreField.base<T>(materials: { T & Material }, layer: number): T & Material
	local found: (T & Material)? = nil
	for _, material in materials do
		if material.kind == "base" and material.minLayer <= layer then
			if not found or material.minLayer > found.minLayer then
				found = material
			end
		end
	end
	return assert(found, "no base material for this layer") :: any
end

function OreField.at<T>(
	materials: { T & Material },
	seed: number,
	index: number,
	layer: number
): T & Material
	local remaining = roll(seed, index)
	for _, material in materials do
		if material.kind == "ore" and material.minLayer <= layer then
			if remaining < material.oreChance then
				return material
			end
			remaining -= material.oreChance
		end
	end
	return OreField.base(materials, layer)
end

return OreField
