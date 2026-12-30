--!strict
-- Colors and materials for every model. A model part names a slot, never a color, so one model can
-- be recolored or upgraded by swapping styles instead of copying geometry.
local DisasterCatalog = require("./DisasterCatalog")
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
	-- The collections in CosmeticCatalog.
	RetroAtomic = {
		displayName = "Retro Atomic",
		slots = {
			Surface = { colorHex = "#9ED8C6", material = "SmoothPlastic" },
			SurfaceTrim = { colorHex = "#FFF1D6", material = "SmoothPlastic" },
			Wood = { colorHex = "#D98B4A", material = "SmoothPlastic" },
			Frame = { colorHex = "#D3DDE4", material = "Metal" },
			Metal = { colorHex = "#C7D2DA", material = "Metal" },
			Trim = { colorHex = "#E2483D", material = "SmoothPlastic" },
			Body = { colorHex = "#8FD6C4", material = "SmoothPlastic" },
			Cap = { colorHex = "#E2483D", material = "SmoothPlastic" },
			Fabric = { colorHex = "#35B6B0", material = "SmoothPlastic" },
			Linen = { colorHex = "#FFF1D6", material = "SmoothPlastic" },
			Glow = { colorHex = "#FFE7A8", material = "Neon" },
		},
	},
	Futuristic = {
		displayName = "Futuristic",
		slots = {
			Surface = { colorHex = "#E6ECF4", material = "SmoothPlastic" },
			SurfaceTrim = { colorHex = "#5AC8FF", material = "Neon" },
			Wood = { colorHex = "#F2F5FA", material = "SmoothPlastic" },
			Frame = { colorHex = "#3B4B66", material = "Metal" },
			Metal = { colorHex = "#C9D6E6", material = "Metal" },
			Trim = { colorHex = "#5AC8FF", material = "Neon" },
			Body = { colorHex = "#F2F5FA", material = "SmoothPlastic" },
			Cap = { colorHex = "#8B7BE8", material = "SmoothPlastic" },
			Fabric = { colorHex = "#5B6BD6", material = "SmoothPlastic" },
			Linen = { colorHex = "#F2F5FA", material = "SmoothPlastic" },
			Glow = { colorHex = "#9BE8FF", material = "Neon" },
		},
	},
	Military = {
		displayName = "Military",
		slots = {
			Surface = { colorHex = "#6B784E", material = "SmoothPlastic" },
			SurfaceTrim = { colorHex = "#444E33", material = "SmoothPlastic" },
			Wood = { colorHex = "#8A774C", material = "SmoothPlastic" },
			Frame = { colorHex = "#3A3F36", material = "SmoothPlastic" },
			Metal = { colorHex = "#7B8477", material = "Metal" },
			Trim = { colorHex = "#D8B04A", material = "SmoothPlastic" },
			Body = { colorHex = "#56663F", material = "SmoothPlastic" },
			Cap = { colorHex = "#B4432F", material = "SmoothPlastic" },
			Fabric = { colorHex = "#6B7A4B", material = "SmoothPlastic" },
			Linen = { colorHex = "#D9CFA8", material = "SmoothPlastic" },
			Glow = { colorHex = "#FFE9B0", material = "Neon" },
		},
	},
	LuxuryBillionaire = {
		displayName = "Luxury Billionaire",
		slots = {
			Surface = { colorHex = "#F4F0EA", material = "Marble" },
			SurfaceTrim = { colorHex = "#D9A93A", material = "Metal" },
			Wood = { colorHex = "#4A2C22", material = "SmoothPlastic" },
			Frame = { colorHex = "#D9A93A", material = "Metal" },
			Metal = { colorHex = "#E3BC5B", material = "Metal" },
			Trim = { colorHex = "#8C1F3B", material = "SmoothPlastic" },
			Body = { colorHex = "#1B1D26", material = "SmoothPlastic" },
			Cap = { colorHex = "#D9A93A", material = "Metal" },
			Fabric = { colorHex = "#7A1C3E", material = "SmoothPlastic" },
			Linen = { colorHex = "#FFF9EE", material = "SmoothPlastic" },
			Glow = { colorHex = "#FFE2A0", material = "Neon" },
		},
	},
	CozyShelter = {
		displayName = "Cozy Shelter",
		slots = {
			Surface = { colorHex = "#E8C79A", material = "SmoothPlastic" },
			SurfaceTrim = { colorHex = "#9A5B3A", material = "SmoothPlastic" },
			Wood = { colorHex = "#B87844", material = "SmoothPlastic" },
			Frame = { colorHex = "#7C4A2D", material = "SmoothPlastic" },
			Metal = { colorHex = "#B98A5A", material = "SmoothPlastic" },
			Trim = { colorHex = "#D9694A", material = "SmoothPlastic" },
			Body = { colorHex = "#7BA37A", material = "SmoothPlastic" },
			Cap = { colorHex = "#E0A043", material = "SmoothPlastic" },
			Fabric = { colorHex = "#C8553D", material = "SmoothPlastic" },
			Linen = { colorHex = "#FBEFD9", material = "SmoothPlastic" },
			Glow = { colorHex = "#FFC873", material = "Neon" },
		},
	},
	Steampunk = {
		displayName = "Steampunk",
		slots = {
			Surface = { colorHex = "#7A4B32", material = "SmoothPlastic" },
			SurfaceTrim = { colorHex = "#C08A3E", material = "Metal" },
			Wood = { colorHex = "#5A3524", material = "SmoothPlastic" },
			Frame = { colorHex = "#A86F2E", material = "Metal" },
			Metal = { colorHex = "#D29A4C", material = "Metal" },
			Trim = { colorHex = "#2F6F66", material = "SmoothPlastic" },
			Body = { colorHex = "#8A5A3A", material = "SmoothPlastic" },
			Cap = { colorHex = "#2F6F66", material = "SmoothPlastic" },
			Fabric = { colorHex = "#6B2F2A", material = "SmoothPlastic" },
			Linen = { colorHex = "#E6D3AE", material = "SmoothPlastic" },
			Glow = { colorHex = "#FFB65A", material = "Neon" },
		},
	},
	-- Over every tool, whatever it is made of.
	GoldenTool = {
		displayName = "Golden",
		slots = {
			ToolHead = { colorHex = "#F2C230", material = "Metal" },
			ToolGrip = { colorHex = "#4A2C22", material = "SmoothPlastic" },
			Metal = { colorHex = "#F2C230", material = "Metal" },
			Wood = { colorHex = "#4A2C22", material = "SmoothPlastic" },
			Trim = { colorHex = "#FFF4DC", material = "SmoothPlastic" },
			Frame = { colorHex = "#C28F1E", material = "Metal" },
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
-- A trophy glows in the color of its disaster.
for _, disaster in DisasterCatalog do
	assert(variants[disaster.id] == nil, `variant {disaster.id} is defined twice`)
	variants[disaster.id] = {
		displayName = disaster.displayName,
		slots = { Glow = { colorHex = disaster.colorHex, material = "Neon" } },
	}
end
variants.GlowCrystal.slots.OreCore.material = "Neon"

local AssetStyles = { slots = slots, variants = variants }

-- `overId` names a second variant that goes on top of the first, such as a collection's colors over an
-- upgrade. An unknown slot or variant is a mistake in a catalog, so it fails loudly.
function AssetStyles.resolve(slot: string, variantId: string?, overId: string?): Style
	for _, id in { overId or "", variantId or "" } do
		if id ~= "" then
			local variant = variants[id]
			assert(variant, `unknown asset variant "{id}"`)
			local style = variant.slots[slot]
			if style then
				return style
			end
		end
	end
	local style = slots[slot]
	assert(style, `unknown asset slot "{slot}"`)
	return style
end

return AssetStyles
