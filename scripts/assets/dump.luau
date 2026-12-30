--!strict
-- Reads the finished .rbxm files back and prints their parts as JSON for preview.mjs, so previews show
-- the files the game loads and not the recipes. Colors can be changed to those of a variant.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local AssetStyles = require("../../src/shared/Config/AssetStyles")
local ModelBuilder = require("./ModelBuilder")

local function parts(id: string, variant: string?): { any }
	local root = roblox.deserializeModel(fs.readFile(`assets/models/{id}.rbxm`))[1]
	local out = {}
	for _, item in root:GetDescendants() do
		local part = item :: any
		if part:IsA("BasePart") and part.Transparency < 1 then
			local style = AssetStyles.resolve(part:GetAttribute("Slot"), variant)
			local parent = part.Parent
			table.insert(out, {
				shape = if part.ClassName == "Part" then part.Shape.Name else part.ClassName,
				size = { part.Size.X, part.Size.Y, part.Size.Z },
				cframe = { part.CFrame:GetComponents() },
				color = if variant then style.colorHex else `#{part.Color:ToHex()}`,
				material = if variant then style.material else part.Material.Name,
				transparency = part.Transparency,
				group = if parent == root then nil else parent.Name,
			})
		end
	end
	return out
end

local models = {}
for _, recipe in ModelBuilder.recipes do
	table.insert(models, {
		id = recipe.id,
		category = recipe.category,
		description = recipe.description,
		kind = recipe.kind,
		sizeCells = recipe.sizeCells,
		motions = recipe.motions,
		parts = parts(recipe.id),
	})
	for index = 2, #(recipe.variants or {}) do
		local variant = (recipe.variants :: { string })[index]
		table.insert(models, {
			id = `{recipe.id} ({AssetStyles.variants[variant].displayName})`,
			category = recipe.category,
			description = recipe.description,
			kind = recipe.kind,
			sizeCells = recipe.sizeCells,
			motions = recipe.motions,
			parts = parts(recipe.id, variant),
		})
	end
end
stdio.write(serde.encode("json", models))
