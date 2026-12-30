--!strict
-- Which tools a player owns, how far each is upgraded, and which are in their hands. Clients see
-- attributes on their Player: EquippedTool, and Tool_<id> with the upgrade level of each one owned.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetCatalog = require(ReplicatedStorage.Shared.Config.AssetCatalog)
local LookCatalog = require(ReplicatedStorage.Shared.Config.LookCatalog)
local ToolCatalog = require(ReplicatedStorage.Shared.Config.ToolCatalog)
local AssetLibrary = require(ReplicatedStorage.Shared.Util.AssetLibrary)
local Progression = require(ReplicatedStorage.Shared.Util.Progression)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local EconomyService = require(script.Parent.EconomyService)
local LookService = require(script.Parent.LookService)
local NetworkService = require(script.Parent.NetworkService)
local ProgressService = require(script.Parent.ProgressService)
local WalletService = require(script.Parent.WalletService)

local ToolService = { Name = "ToolService" }

local open: { [Player]: PlayerSchema.PlayerData } = {}

local function refuse(player: Player, reason: string)
	NetworkService.notify(player, "Bad", `Can't do that: {reason}`)
end

local function publish(player: Player, data: PlayerSchema.PlayerData)
	for toolId, level in data.tools do
		player:SetAttribute(`Tool_{toolId}`, level)
	end
	player:SetAttribute("EquippedTool", data.equippedTool)
end

local function countStats(player: Player, data: PlayerSchema.PlayerData)
	local owned = 0
	for _ in data.tools do
		owned += 1
	end
	ProgressService.raise(player, "toolsOwned", owned)
end

-- Puts the digging tool in use, and any repair tool, in the player's Roblox backpack.
local function giveTools(player: Player)
	local data = open[player]
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not data or not backpack then
		return
	end
	for _, place in { player.Character :: Instance?, backpack :: Instance? } do
		if place then
			for _, child in place:GetChildren() do
				if child:IsA("Tool") and child:GetAttribute("ToolId") then
					child:Destroy()
				end
			end
		end
	end
	local skin: string? = nil
	for _, look in LookCatalog do
		if look.id == LookService.active(player, "ToolSkin") then
			skin = look.variant
		end
	end
	for _, entry in ToolCatalog do
		local inUse = entry.kind == "Repair" or entry.id == data.equippedTool
		if not data.tools[entry.id] or not inUse then
			continue
		end
		local tool = AssetLibrary.clone(AssetCatalog.tools[entry.id]) :: Tool
		if skin then
			AssetLibrary.applyVariant(tool, skin)
		end
		tool.Name = entry.displayName
		tool.CanBeDropped = false
		tool:SetAttribute("ToolId", entry.id)
		-- DigController takes it in hand. Equipping it here leaves it loose until the player's device
		-- runs the character, and on a slow device it falls out of the world before that.
		tool.Parent = backpack
	end
end

-- SessionService calls these after ProgressService has the player's data, and before it goes.
function ToolService.open(player: Player, data: PlayerSchema.PlayerData)
	open[player] = data
	publish(player, data)
	countStats(player, data)
end

function ToolService.close(player: Player)
	open[player] = nil
end

-- The tool in the player's hand and its power, if it is of this kind and really theirs.
function ToolService.held(player: Player, kind: "Dig" | "Repair"): (ToolCatalog.Tool?, number)
	local data = open[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local held = character and character:FindFirstChildOfClass("Tool")
	if not data or not held or not humanoid or humanoid.Health <= 0 then
		return nil, 0
	end
	local toolId = held:GetAttribute("ToolId")
	local entry = if type(toolId) == "string" then Progression.tool(toolId) else nil
	local level = if entry then data.tools[entry.id] else nil
	if not entry or not level or entry.kind ~= kind then
		return nil, 0
	end
	if kind == "Dig" and entry.id ~= data.equippedTool then
		return nil, 0
	end
	return entry, Progression.toolPower(entry, level)
end

local function equip(player: Player, data: PlayerSchema.PlayerData, toolId: string)
	data.equippedTool = toolId
	giveTools(player)
	publish(player, data)
end

local function onBuy(player: Player, toolId: string)
	local data = open[player]
	local entry = Progression.tool(toolId)
	if not data or not entry or not entry.forSale then
		return
	end
	if not EconomyService.isAt(player, "ToolShop") then
		return refuse(player, "go to the Tool Shop first")
	end
	if data.tools[toolId] then
		return refuse(player, "you already own it")
	end
	if ProgressService.getLevel(player) < entry.unlockLevel then
		return refuse(player, `reach level {entry.unlockLevel} first`)
	end
	local cost = { cash = entry.price, materials = entry.materials }
	local missing = WalletService.shortfall(player, cost)
	if missing then
		return refuse(player, missing)
	end
	WalletService.spend(player, cost)
	data.tools[toolId] = 1
	NetworkService.notify(player, "Good", `You got the {entry.displayName}`)
	if entry.kind == "Dig" then
		equip(player, data, toolId)
	else
		giveTools(player)
		publish(player, data)
	end
	countStats(player, data)
end

local function onEquip(player: Player, toolId: string)
	local data = open[player]
	local entry = Progression.tool(toolId)
	if data and entry and entry.kind == "Dig" and data.tools[toolId] then
		if data.equippedTool ~= toolId then
			equip(player, data, toolId)
		end
	end
end

local function onUpgrade(player: Player, toolId: string)
	local data = open[player]
	local entry = Progression.tool(toolId)
	local level = if data then data.tools[toolId] else nil
	if not data or not entry or not level then
		return
	end
	if not EconomyService.isAt(player, "ToolShop") then
		return refuse(player, "go to the Tool Shop first")
	end
	local cost = Progression.toolUpgrade(entry, level)
	if not cost then
		return refuse(player, "it is already the best it can be")
	end
	local missing = WalletService.shortfall(player, cost)
	if missing then
		return refuse(player, missing)
	end
	WalletService.spend(player, cost)
	data.tools[toolId] = level + 1
	publish(player, data)
	NetworkService.notify(player, "Good", `{entry.displayName} is now level {level + 1}`)
	ProgressService.record(player, "toolUpgrades", 1)
end

function ToolService.Init()
	LookService.onChanged(function(player: Player, kind: LookCatalog.Kind)
		if kind == "ToolSkin" and player.Character then
			giveTools(player)
		end
	end)
	NetworkService.bind("BuyTool", onBuy)
	NetworkService.bind("EquipTool", onEquip)
	NetworkService.bind("UpgradeTool", onUpgrade)
end

function ToolService.Start()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			-- The backpack is refilled after this event, and a tool given before that is lost.
			character:WaitForChild("Humanoid", 10)
			task.wait()
			if player.Character == character then
				giveTools(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return ToolService
