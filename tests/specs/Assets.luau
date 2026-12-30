--!strict
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local AssetCatalog = require("../../src/shared/Config/AssetCatalog")
local AssetIndex = require("../../scripts/assets/AssetIndex")
local AssetStyles = require("../../src/shared/Config/AssetStyles")
local CosmeticCatalog = require("../../src/shared/Config/CosmeticCatalog")
local GameConfig = require("../../src/shared/Config/GameConfig")
local MaterialCatalog = require("../../src/shared/Config/MaterialCatalog")
local LookCatalog = require("../../src/shared/Config/LookCatalog")
local ModelBuilder = require("../../scripts/assets/ModelBuilder")
local StructureCatalog = require("../../src/shared/Config/StructureCatalog")
local ToolCatalog = require("../../src/shared/Config/ToolCatalog")
local ToolMotionCatalog = require("../../src/shared/Config/ToolMotionCatalog")

-- A collection's colors go on any structure, so recipes do not list them.
local collections: { [string]: boolean } = {}
for _, collection in CosmeticCatalog do
	collections[collection.id] = true
end

local REBUILD = "run `lune run scripts/assets/build`"

local recipes: { [string]: any } = {}
for _, recipe in ModelBuilder.recipes do
	assert(not recipes[recipe.id], `two recipes are named {recipe.id}`)
	recipes[recipe.id] = recipe
end

local function sameFrame(a: any, b: any): boolean
	local left, right = { a:GetComponents() }, { b:GetComponents() }
	for index, value in left do
		if math.abs(value - right[index]) > 0.001 then
			return false
		end
	end
	return true
end

local function assertSame(saved: any, built: any, path: string)
	assert(
		saved.ClassName == built.ClassName and saved.Name == built.Name,
		`{path} is stale: {REBUILD}`
	)
	if saved:IsA("BasePart") then
		local matches = sameFrame(saved.CFrame, built.CFrame)
			and (saved.Size - built.Size).Magnitude < 0.001
			and saved.Color:ToHex() == built.Color:ToHex()
			and saved.Material == built.Material
			and math.abs(saved.Transparency - built.Transparency) < 0.001
			and saved.CanCollide == built.CanCollide
			and saved.Anchored == built.Anchored
		assert(matches, `{path}/{saved.Name} is stale: {REBUILD}`)
	end
	local left, right = saved:GetChildren(), built:GetChildren()
	assert(#left == #right, `{path} is stale: {REBUILD}`)
	for index, child in left do
		assertSame(child, right[index], `{path}/{saved.Name}`)
	end
end

return {
	["saved models match their recipes and hold no scripts"] = function()
		for id, recipe in recipes do
			local roots = roblox.deserializeModel(fs.readFile(`assets/models/{id}.rbxm`))
			assert(#roots == 1, id)
			assertSame(roots[1], ModelBuilder.build(recipe), id)
			for _, item in (roots[1] :: any):GetDescendants() do
				assert(not item:IsA("LuaSourceContainer"), `{id} contains a script`)
			end
		end
		for _, file in fs.readDir("assets/models") do
			local id = string.match(file, "^(.+)%.rbxm$")
			assert(not id or recipes[id], `{file} has no recipe`)
		end
	end,

	["the asset index is current"] = function()
		local saved = string.gsub(fs.readFile("docs/ASSET_INDEX.md"), "\r\n", "\n")
		assert(saved == AssetIndex.render(), REBUILD)
	end,

	["every tool, structure and material has a model"] = function()
		local function check(refs: { [string]: any }, id: string)
			local ref = assert(refs[id], `{id} has no model`)
			local recipe = assert(recipes[ref.model], `{id} uses missing model {ref.model}`)
			assert(
				ref.variant == nil
					or collections[ref.variant]
					or table.find(recipe.variants or {}, ref.variant),
				`{ref.model} does not come in {ref.variant}`
			)
		end
		for _, tool in ToolCatalog do
			check(AssetCatalog.tools, tool.id)
		end
		for _, structure in StructureCatalog do
			check(AssetCatalog.structures, structure.id)
			local size = recipes[AssetCatalog.structures[structure.id].model].sizeCells
			local wanted = structure.sizeCells
			assert(
				size.x == wanted.x and size.y == wanted.y and size.z == wanted.z,
				`{structure.id} is a different size from its model`
			)
		end
		for _, look in LookCatalog do
			assert(not look.model or recipes[look.model], `{look.id} uses a missing model`)
			assert(not look.variant or AssetStyles.variants[look.variant], look.id)
		end
		for _, material in MaterialCatalog do
			if material.kind ~= "made" then
				check(AssetCatalog.pickups, material.id)
			end
			if material.kind == "ore" then
				check(AssetCatalog.deposits, material.id)
			end
		end
	end,

	["structures stay inside their cells and pivot at the base"] = function()
		local cell = GameConfig.cellSizeStuds
		for id, recipe in recipes do
			local model = ModelBuilder.build(recipe)
			if recipe.kind == "Structure" then
				local size = assert(recipe.sizeCells, id)
				local low, high = AssetIndex.bounds(model)
				local slack = 0.05
				assert(low[1] >= -size.x * cell / 2 - slack, `{id} sticks out to the left`)
				assert(high[1] <= size.x * cell / 2 + slack, `{id} sticks out to the right`)
				assert(low[2] >= -slack, `{id} goes below its cell: {low[2]}`)
				assert(high[2] <= size.y * cell + slack, `{id} is too tall: {high[2]}`)
				assert(low[3] >= -size.z * cell / 2 - slack, `{id} sticks out of the front`)
				assert(high[3] <= size.z * cell / 2 + slack, `{id} sticks out of the back`)
			end
			if recipe.kind ~= "Tool" then
				local pivot = model.PrimaryPart.CFrame * model.PrimaryPart.PivotOffset
				assert(sameFrame(pivot, roblox.CFrame.new()), `{id} does not pivot at its base`)
			end
		end
	end,

	["structures moved toward their back stay in their cells"] = function()
		for _, structure in StructureCatalog do
			local model = ModelBuilder.build(recipes[AssetCatalog.structures[structure.id].model])
			local _, high = AssetIndex.bounds(model)
			local back = high[3] + structure.backOffsetStuds
			local limit = structure.sizeCells.z * GameConfig.cellSizeStuds / 2
			assert(back <= limit + 0.05, `{structure.id} goes {back - limit} into the wall`)
		end
	end,

	["tools are held upright by their origin"] = function()
		for id, recipe in recipes do
			if recipe.kind == "Tool" then
				local tool = (
					roblox.deserializeModel(fs.readFile(`assets/models/{id}.rbxm`)) :: any
				)[1]
				local held = tool.Handle.CFrame * tool.Grip
				assert(sameFrame(held, roblox.CFrame.new()), `{id} is held at an angle: {REBUILD}`)
			end
		end
	end,

	["every tool model has a motion that fits its cooldown"] = function()
		for id, recipe in recipes do
			if recipe.kind == "Tool" then
				local motion = assert(ToolMotionCatalog[id], `{id} has no motion`)
				local frames = motion.frames
				assert(frames[1].at == 0 and frames[#frames].at == 1, `{id} is not a full cycle`)
				assert(motion.impactAt > 0 and motion.impactAt < 1, id)
				for index, frame in frames do
					assert(
						index == 1 or frame.at > frames[index - 1].at,
						`{id} frames are out of order`
					)
					for joint, angles in frame.pose do
						assert(frames[1].pose[joint], `{id} adds {joint} partway through`)
						local first = if index == #frames then frames[1].pose[joint] else angles
						for axis = 1, 3 do
							assert(first[axis] == angles[axis], `{id} jumps when it repeats`)
						end
					end
					for joint in frames[1].pose do
						assert(frame.pose[joint], `{id} drops {joint} partway through`)
					end
				end
			end
		end
		for _, tool in ToolCatalog do
			local motion = ToolMotionCatalog[AssetCatalog.tools[tool.id].model]
			assert(motion.cycleSeconds <= tool.cooldownSeconds, `{tool.id} swings too slowly`)
		end
	end,

	["models stay cheap to draw"] = function()
		for id, recipe in recipes do
			-- One cell gets 16 parts. A structure that fills more cells gets more, up to 32.
			local size = recipe.sizeCells
			local cells = if size then size.x * size.y * size.z else 1
			local limit = math.min(16 * cells, 32)
			assert(
				#recipe.parts <= limit,
				`{id} has {#recipe.parts} parts, and the limit is {limit}`
			)
		end
	end,

	["surfaces of different colors never share a plane"] = function()
		-- Roblox flickers between two faces drawn at the same depth.
		for id, recipe in recipes do
			local boxes = {}
			for _, part in recipe.parts do
				local r = part.rotation
				if
					part.shape == "Block"
					and not part.hidden
					and r[1] == 0
					and r[2] == 0
					and r[3] == 0
				then
					table.insert(boxes, part)
				end
			end
			for i, a in boxes do
				for j = i + 1, #boxes do
					local b = boxes[j]
					for axis = 1, 3 do
						local overlaps = a.slot ~= b.slot and a.group == b.group
						for other = 1, 3 do
							if other ~= axis then
								local gap = math.abs(a.position[other] - b.position[other])
								overlaps = overlaps
									and gap < (a.size[other] + b.size[other]) / 2 - 0.01
							end
						end
						for _, side in { -0.5, 0.5 } do
							local faceA = a.position[axis] + side * a.size[axis]
							local faceB = b.position[axis] + side * b.size[axis]
							-- The bottom of a model rests on the floor, where nobody sees it.
							local seen = axis ~= 2 or faceA > 0.01
							assert(
								not (overlaps and seen and math.abs(faceA - faceB) < 0.005),
								`{id}: {a.name} and {b.name} share a face on axis {axis} at {faceA}`
							)
						end
					end
				end
			end
		end
	end,

	["styles use real Roblox materials"] = function()
		local function check(style: any)
			assert(string.match(style.colorHex, "^#%x%x%x%x%x%x$"), style.colorHex)
			assert((roblox.Enum.Material :: any)[style.material], style.material)
		end
		for _, style in AssetStyles.slots do
			check(style)
		end
		for id, variant in AssetStyles.variants do
			for slot, style in variant.slots do
				assert(AssetStyles.slots[slot], `{id} replaces unknown slot {slot}`)
				check(style)
			end
		end
		assert(not pcall(AssetStyles.resolve, "Nope"), "accepted an unknown slot")
		assert(not pcall(AssetStyles.resolve, "Body", "Nope"), "accepted an unknown variant")
	end,

	["every sound and icon has a file, and every file an entry"] = function()
		local function check(entries: { [string]: any }, folder: string, extension: string)
			for name, entry in entries do
				assert(entry.robloxId >= 0, name)
				assert(fs.isFile(`{folder}/{name}.{extension}`), `{name} has no file`)
			end
			for _, file in fs.readDir(folder) do
				local name = string.match(file, `^(.+)%.{extension}$`)
				assert(not name or entries[name], `{file} is not in AssetCatalog`)
			end
		end
		check(AssetCatalog.sounds, "assets/audio", "ogg")
		check(AssetCatalog.images, "assets/images", "png")
	end,
}
