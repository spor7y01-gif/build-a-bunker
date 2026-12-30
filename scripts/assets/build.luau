--!strict
-- Writes assets/models and docs/ASSET_INDEX.md from the recipes. Run: lune run scripts/assets/build
local fs = require("@lune/fs")

local AssetIndex = require("./AssetIndex")
local ModelBuilder = require("./ModelBuilder")

local kept: { [string]: boolean } = {}
for _, recipe in ModelBuilder.recipes do
	local file = `{recipe.id}.rbxm`
	kept[file] = true
	fs.writeFile(`assets/models/{file}`, ModelBuilder.serialize(recipe))
end
for _, file in fs.readDir("assets/models") do
	if string.match(file, "%.rbxm$") and not kept[file] then
		fs.removeFile(`assets/models/{file}`)
		print(`removed {file}, which has no recipe`)
	end
end
fs.writeFile("docs/ASSET_INDEX.md", AssetIndex.render())
print(`{#ModelBuilder.recipes} models and the asset index are up to date`)
