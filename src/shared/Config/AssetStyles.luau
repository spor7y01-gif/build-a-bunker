--!strict
-- Colors and materials for every model. A model part names a slot, never a color, so one model can
-- be recolored or upgraded by swapping styles instead of copying geometry.
local MaterialCatalog = require("./MaterialCatalog")

export type Style = {
	colorHex: string,
	material: string, -- An Enum.Material name.
	transparency: number?,
}

export type Variant = {
	displayName: string,
	slots: { [string]: Style },
}

-- The look of each slot when a variant does not replace it.
local slots: { [string]: Style } = {
	-- Painted machine panels, and the orange used on anything a player touches or grips.
	Body = { colorHex = "#2F8F8B", material = "SmoothPlastic" },
	Trim = { colorHex = "#F08A2C", material = "SmoothPlastic" },
	Frame = { colorHex = "#3A4450", material = "SmoothPlastic" },
	Metal = { colorHex = "#A9B4BF", material = "Metal" },
	Rubber = { colorHex = "#23282E", material = "SmoothPlastic" },

	-- The two slots that structural upgrades replace.
	Surface = { colorHex = "#B07A45", material = "SmoothPlastic" },
	SurfaceTrim = { colorHex = "#7C5230", material = "SmoothPlastic" },

	-- The two slots that tool upgrades replace.
	ToolHead = { colorHex = "#A4552F", material = "SmoothPlastic" },
	ToolGrip = { colorHex = "#8A5A34", material = "SmoothPlastic" },

	Wood = { colorHex = "#B07A45", material = "SmoothPlastic" },
	Soil = { colorHex = "#6B4A32", material = "SmoothPlastic" },
	Cap = { colorHex = "#E4573D", material = "SmoothPlastic" },
	Stem = { colorHex = "#F3E3C7", material = "SmoothPlastic" },
	Fabric = { colorHex = "#4C6FA8", material = "SmoothPlastic" },
	Linen = { colorHex = "#EFE9DC", material = "SmoothPlastic" },
	Rock = { colorHex = "#7F8A99", material = "SmoothPlastic" },
	Ore = { colorHex = "#E08A4B", material = "SmoothPlastic" },
	OreCore = { colorHex = "#E08A4B", material = "SmoothPlastic" }, -- Glows on crystals.

	Glass = { colorHex = "#BFE9F5", material = "Glass", transparency = 0.5 },
	Liquid = { colorHex = "#4FB9F0", material = "SmoothPlastic", transparency = 0.15 },
	Glow = { colorHex = "#FFD27A", material = "Neon" },
	Heat = { colorHex = "#FF7A2F", material = "Neon" },
	Alarm = { colorHex = "#FF4B3A", material = "Neon" },
	-- Recolored in play to show whether a machine is working. Pair it with an icon or a sound,
	-- because color alone does not reach every player.
	Status = { colorHex = "#5CF27A", material = "Neon" },
}

local variants: { [string]: Variant } = {
	Timber = {
		displayName = "Timber",
		slots = {
			Surface = { colorHex = "#B07A45", material = "SmoothPlastic" },
			SurfaceTrim = { colorHex = "#7C5230", material = "SmoothPlastic" },
		},
	},
	Concrete = {
		displayName = "Concrete",
		slots = {
			Surface = { colorHex = "#A7AFB5", material = "SmoothPlastic" },
			SurfaceTrim = { colorHex = "#6C757D", material = "SmoothPlastic" },
		},
	},
	Steel = {
		displayName = "Steel",
		slots = {
			Surface = { colorHex = "#5E7388", material = "Metal" },
			SurfaceTrim = { colorHex = "#F08A2C", material = "SmoothPlastic" },
		},
	},
	-- Machine upgrades. The first is the look in the model file.
	MarkOne = { displayName = "Mk I", slots = {} },
	MarkTwo = {
		displayName = "Mk II",
		slots = {
			Trim = { colorHex = "#FFD23F", material = "SmoothPlastic" },
			Frame = { colorHex = "#55657A", material = "Metal" },
		},
	},
	MarkThree = {
		displayName = "Mk III",
		slots = {
			Trim = { colorHex = "#5AC8FF", material = "Neon" },
			Frame = { colorHex = "#D5DEE6", material = "Metal" },
		},
	},
	RustyTool = {
		displayName = "Rusty",
		slots = {
			ToolHead = { colorHex = "#A4552F", material = "SmoothPlastic" },
			ToolGrip = { colorHex = "#8A5A34", material = "SmoothPlastic" },
		},
	},
	SteelTool = {
		displayName = "Steel",
		slots = {
			ToolHead = { colorHex = "#C9D3DC", material = "Metal" },
			ToolGrip = { colorHex = "#F08A2C", material = "SmoothPlastic" },
		},
	},
}

-- Rock pieces take the color of the material they came from, so there is one place to change it.
for _, material in MaterialCatalog do
	assert(variants[material.id] == nil, `variant {material.id} is defined twice`)
	local style: Style = { colorHex = material.colorHex, material = "SmoothPlastic" }
	variants[material.id] = {
		displayName = material.displayName,
		slots = if material.kind == "ore"
			then { Ore = style, OreCore = table.clone(style) }
			else { Rock = style },
	}
end
variants.GlowCrystal.slots.OreCore.material = "Neon"

local AssetStyles = { slots = slots, variants = variants }

-- An unknown slot or variant is a mistake in a catalog, so it fails loudly.
function AssetStyles.resolve(slot: string, variantId: string?): Style
	if variantId then
		local variant = variants[variantId]
		assert(variant, `unknown asset variant "{variantId}"`)
		local style = variant.slots[slot]
		if style then
			return style
		end
	end
	local style = slots[slot]
	assert(style, `unknown asset slot "{slot}"`)
	return style
end

return AssetStyles
