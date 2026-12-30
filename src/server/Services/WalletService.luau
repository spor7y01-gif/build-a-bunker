--!strict
-- The only place that changes a player's cash and backpack. Clients see the result as attributes on
-- their Player: Cash, BackpackUsed, BackpackCapacity and one Material_<id> for each kind carried.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local MaterialCatalog = require(ReplicatedStorage.Shared.Config.MaterialCatalog)
local BuildCost = require(ReplicatedStorage.Shared.Util.BuildCost)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local NetworkService = require(script.Parent.NetworkService)

type Cost = BuildCost.Cost

local WalletService = { Name = "WalletService" }

local wallets: { [Player]: PlayerSchema.PlayerData } = {}

local function used(data: PlayerSchema.PlayerData): number
	local total = 0
	for _, count in data.backpack do
		total += count
	end
	return total
end

local function publish(player: Player, data: PlayerSchema.PlayerData)
	player:SetAttribute("Cash", data.cash)
	player:SetAttribute("BackpackUsed", used(data))
	player:SetAttribute("BackpackCapacity", GameConfig.backpackCapacity)
	for _, material in MaterialCatalog do
		player:SetAttribute(`Material_{material.id}`, data.backpack[material.id])
	end
end

-- SessionService calls these when the player's data arrives and before it goes.
function WalletService.open(player: Player, data: PlayerSchema.PlayerData)
	wallets[player] = data
	publish(player, data)
end

function WalletService.close(player: Player)
	wallets[player] = nil
end

-- What the player lacks for a cost, as text to show them, or nil when they can pay.
function WalletService.shortfall(player: Player, cost: Cost): string?
	local data = wallets[player]
	if not data then
		return "your data is not loaded"
	end
	if data.cash < cost.cash then
		return `needs ${cost.cash - data.cash} more`
	end
	for _, material in MaterialCatalog do
		local missing = (cost.materials[material.id] or 0) - (data.backpack[material.id] or 0)
		if missing > 0 then
			return `needs {missing} more {material.displayName}`
		end
	end
	return nil
end

-- Takes the whole cost, or nothing. Returns false when the player cannot pay.
function WalletService.spend(player: Player, cost: Cost): boolean
	local data = wallets[player]
	if not data or WalletService.shortfall(player, cost) then
		return false
	end
	data.cash -= cost.cash
	for id, count in cost.materials do
		local left = (data.backpack[id] or 0) - count
		data.backpack[id] = if left > 0 then left else nil
	end
	publish(player, data)
	return true
end

-- Gives back a cost. Returned materials may go over the backpack's limit instead of being lost.
function WalletService.grant(player: Player, cost: Cost)
	local data = wallets[player]
	if not data then
		return
	end
	data.cash += cost.cash
	for id, count in cost.materials do
		data.backpack[id] = (data.backpack[id] or 0) + count
	end
	publish(player, data)
end

-- Puts one piece of material in the backpack. Returns false when it is full.
function WalletService.collect(player: Player, materialId: string): boolean
	local data = wallets[player]
	if not data or used(data) >= GameConfig.backpackCapacity then
		return false
	end
	data.backpack[materialId] = (data.backpack[materialId] or 0) + 1
	publish(player, data)
	return true
end

function WalletService.Init()
	NetworkService.bind("DiscardMaterial", function(player: Player, materialId: string)
		local data = wallets[player]
		if data and data.backpack[materialId] then
			data.backpack[materialId] = nil
			publish(player, data)
		end
	end)
end

return WalletService
