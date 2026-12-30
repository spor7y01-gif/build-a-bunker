--!strict
-- Things lying on the surface that anyone may walk over and take once the danger has passed. Nobody
-- can take them during a disaster, because those who were knocked out cannot be hurt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AssetCatalog = require(ReplicatedStorage.Shared.Config.AssetCatalog)
local BuildConfig = require(ReplicatedStorage.Shared.Config.BuildConfig)
local AssetLibrary = require(ReplicatedStorage.Shared.Util.AssetLibrary)
local Guard = require(ReplicatedStorage.Shared.Util.Guard)
local DisasterState = require(script.Parent.Parent.Disasters.DisasterState)
local BoostService = require(script.Parent.BoostService)

local COLLECT_INTERVAL_SECONDS = 0.2
local FLOAT_STUDS = 0.4

local LootService = { Name = "LootService" }

local folder = Instance.new("Folder")
folder.Name = "Loot"
local loot: { { materialId: string, model: Model } } = {} -- Oldest first.

-- Beyond `most`, the oldest disappears.
function LootService.drop(materialId: string, position: Vector3, most: number)
	while #loot >= most do
		local oldest = assert(table.remove(loot, 1))
		oldest.model:Destroy()
	end
	local model = AssetLibrary.clone(AssetCatalog.pickups[materialId]) :: Model
	model.Name = "Loot"
	model:SetAttribute("MaterialId", materialId)
	model:PivotTo(
		CFrame.new(position + Vector3.yAxis * FLOAT_STUDS)
			* CFrame.Angles(0, math.random() * math.pi * 2, 0)
	)
	model.Parent = folder
	table.insert(loot, { materialId = materialId, model = model })
end

function LootService.clear()
	for _, item in loot do
		item.model:Destroy()
	end
	table.clear(loot)
end

local function collectNearby()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not humanoid or humanoid.Health <= 0 then
			continue
		end
		local position = character:GetPivot().Position
		for i = #loot, 1, -1 do
			local item = loot[i]
			local distance = (item.model:GetPivot().Position - position).Magnitude
			if
				distance <= BuildConfig.pickupReachStuds
				and BoostService.collect(player, item.materialId)
			then
				item.model:Destroy()
				table.remove(loot, i)
			end
		end
	end
end

function LootService.Init()
	folder.Parent = Workspace
end

function LootService.Start()
	task.spawn(function()
		while true do
			task.wait(COLLECT_INTERVAL_SECONDS)
			if #loot > 0 and DisasterState.phase() ~= "Active" then
				Guard.call("collect loot", collectNearby)
			end
		end
	end)
end

return LootService
