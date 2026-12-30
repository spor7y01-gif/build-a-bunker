--!strict
-- Digging: gives players their tool, checks each swing, and drops what they dig up for them to
-- collect. PlotService decides which cells may be dug.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetCatalog = require(ReplicatedStorage.Shared.Config.AssetCatalog)
local BuildConfig = require(ReplicatedStorage.Shared.Config.BuildConfig)
local ToolCatalog = require(ReplicatedStorage.Shared.Config.ToolCatalog)
local AssetLibrary = require(ReplicatedStorage.Shared.Util.AssetLibrary)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local SessionService = require(script.Parent.SessionService)
local WalletService = require(script.Parent.WalletService)

-- Messages do not arrive evenly spaced, so a swing may come this early. The next one then has to wait
-- longer, which keeps the average speed right.
local EARLY_SECONDS = 0.12
-- A little further than the client allows, because the character has moved on since it asked.
local REACH_MARGIN_STUDS = 3
local COLLECT_INTERVAL_SECONDS = 0.2
local FULL_NOTICE_SECONDS = 6

type Pickup = { plotId: number, materialId: string, model: Model }

local DigService = { Name = "DigService" }

local nextSwingAt: { [Player]: number } = {}
local nextFullNoticeAt: { [Player]: number } = {}
local pickups: { Pickup } = {} -- Oldest first.

local function toolFor(player: Player): ToolCatalog.Tool?
	local data = SessionService.getData(player)
	for _, tool in ToolCatalog do
		if data and tool.id == data.equippedTool then
			return tool
		end
	end
	return nil
end

local function giveTool(player: Player)
	local entry = toolFor(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not entry or not humanoid or not backpack then
		return
	end
	local tool = AssetLibrary.clone(AssetCatalog.tools[entry.id]) :: Tool
	tool.Name = entry.displayName
	tool.CanBeDropped = false
	tool:SetAttribute("ToolId", entry.id)
	tool.Parent = backpack
	-- In the hand from the start, so that digging needs no extra step.
	humanoid:EquipTool(tool)
end

local function removePickup(pickup: Pickup)
	local index = table.find(pickups, pickup)
	if index then
		table.remove(pickups, index)
	end
	pickup.model:Destroy()
end

local function dropPickup(plotId: number, materialId: string, x: number, y: number, z: number)
	local contents = PlotService.getContents(plotId)
	if not contents then
		return
	end
	-- Something dug from a ceiling lands on the floor below.
	while PlotService.isOpen(plotId, x, y + 1, z) do
		y += 1
	end

	local count = 0
	local oldest: Pickup? = nil
	for _, pickup in pickups do
		if pickup.plotId == plotId then
			count += 1
			oldest = oldest or pickup
		end
	end
	if oldest and count >= BuildConfig.maxPickups then
		removePickup(oldest)
	end

	local model = AssetLibrary.clone(AssetCatalog.pickups[materialId]) :: Model
	model.Name = "Pickup"
	model:SetAttribute("MaterialId", materialId)
	model:PivotTo(
		PlotSpace.cellFrame(plotId, x, y, z)
			* CFrame.new(0, -PlotSpace.HALF_CELL_STUDS + 0.3, 0)
			* CFrame.Angles(0, math.random() * math.pi * 2, 0)
	)
	model.Parent = contents
	table.insert(pickups, { plotId = plotId, materialId = materialId, model = model })
end

local function onDig(player: Player, plotId: number, x: number, y: number, z: number)
	local entry = toolFor(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local held = character and character:FindFirstChildOfClass("Tool")
	if not entry or not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	if not held or held:GetAttribute("ToolId") ~= entry.id then
		return
	end
	-- Cells outside the grid are refused by PlotService, but need a plot to measure from.
	if not PlotService.getOwner(plotId) then
		return
	end
	local distance = PlotSpace.distanceToCell(plotId, x, y, z, character:GetPivot().Position)
	if distance > BuildConfig.digReachStuds + REACH_MARGIN_STUDS then
		return
	end
	local now = os.clock()
	local readyAt = nextSwingAt[player] or 0
	if now < readyAt - EARLY_SECONDS then
		return
	end

	local ok, reason, material = PlotService.damageCell(player, plotId, x, y, z, entry.digPower)
	if not ok then
		if reason ~= "already dug" then
			NetworkService.notify(player, "Bad", `Can't dig here: {reason}`)
		end
		return
	end
	nextSwingAt[player] = math.max(now, readyAt) + entry.cooldownSeconds
	if material then
		dropPickup(plotId, material.id, x, y, z)
	end
end

local function collectNearby()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not humanoid or humanoid.Health <= 0 then
			continue
		end
		local position = character:GetPivot().Position
		for _, pickup in table.clone(pickups) do
			local distance = (pickup.model:GetPivot().Position - position).Magnitude
			if distance > BuildConfig.pickupReachStuds then
				continue
			end
			-- Visitors may look, but the digging belongs to whoever may build here.
			if not PlotService.canBuild(player, pickup.plotId) then
				continue
			end
			if WalletService.collect(player, pickup.materialId) then
				removePickup(pickup)
			elseif os.clock() >= (nextFullNoticeAt[player] or 0) then
				nextFullNoticeAt[player] = os.clock() + FULL_NOTICE_SECONDS
				NetworkService.notify(player, "Bad", "Your backpack is full")
			end
		end
	end
end

function DigService.Init()
	NetworkService.bind("Dig", onDig)
end

function DigService.Start()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			-- The backpack is refilled after this event, and a tool given before that is lost.
			character:WaitForChild("Humanoid", 10)
			task.wait()
			if player.Character == character then
				giveTool(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		nextSwingAt[player] = nil
		nextFullNoticeAt[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(COLLECT_INTERVAL_SECONDS)
			-- A plot that was released took its pickups with it.
			for i = #pickups, 1, -1 do
				if not pickups[i].model.Parent then
					table.remove(pickups, i)
				end
			end
			collectNearby()
		end
	end)
end

return DigService
