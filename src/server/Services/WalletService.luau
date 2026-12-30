--!strict
-- The only place that changes a player's cash and materials. Clients see the result as attributes on
-- their Player: Cash, BackpackUsed, BackpackCapacity, StorageCapacity and one Material_<id> for each
-- kind they have. RepairKits is how many repair kits they have left.
--
-- Each resource fills the bunker's storage first. What does not fit there takes backpack space, as rock
-- and ore always do.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BunkerTierCatalog = require(ReplicatedStorage.Shared.Config.BunkerTierCatalog)
local MaterialCatalog = require(ReplicatedStorage.Shared.Config.MaterialCatalog)
local BuildCost = require(ReplicatedStorage.Shared.Util.BuildCost)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local NetworkService = require(script.Parent.NetworkService)

type Cost = BuildCost.Cost
type Wallet = { data: PlayerSchema.PlayerData, crateStorage: number }

local WalletService = { Name = "WalletService" }

local wallets: { [Player]: Wallet } = {}

local function capacity(wallet: Wallet): number
	return BunkerTierCatalog[PlayerSchema.bestTier(wallet.data)].backpackCapacity
end

local function storage(wallet: Wallet): number
	return BunkerTierCatalog[PlayerSchema.bestTier(wallet.data)].storagePerResource
		+ wallet.crateStorage
end

local function inBackpack(wallet: Wallet, material: MaterialCatalog.Material): number
	local count = wallet.data.backpack[material.id] or 0
	return if material.group == "Haul" then count else math.max(0, count - storage(wallet))
end

local function used(wallet: Wallet): number
	local total = 0
	for _, material in MaterialCatalog do
		total += inBackpack(wallet, material)
	end
	return total
end

local function publish(player: Player, wallet: Wallet)
	player:SetAttribute("Cash", wallet.data.cash)
	player:SetAttribute("BackpackUsed", used(wallet))
	player:SetAttribute("BackpackCapacity", capacity(wallet))
	player:SetAttribute("StorageCapacity", storage(wallet))
	player:SetAttribute("RepairKits", wallet.data.repairKits)
	for _, material in MaterialCatalog do
		player:SetAttribute(`Material_{material.id}`, wallet.data.backpack[material.id])
	end
end

local function add(wallet: Wallet, materialId: string, count: number)
	local total = (wallet.data.backpack[materialId] or 0) + count
	wallet.data.backpack[materialId] = if total > 0 then total else nil
end

-- SessionService calls these when the player's data arrives and before it goes.
function WalletService.open(player: Player, data: PlayerSchema.PlayerData)
	local wallet: Wallet = { data = data, crateStorage = 0 }
	wallets[player] = wallet
	publish(player, wallet)
end

function WalletService.close(player: Player)
	wallets[player] = nil
end

-- Call after the bunker's tier or its storage crates change. Without `crateStorage` the crates stay.
function WalletService.refreshCapacity(player: Player, crateStorage: number?)
	local wallet = wallets[player]
	if wallet then
		wallet.crateStorage = crateStorage or wallet.crateStorage
		publish(player, wallet)
	end
end

function WalletService.count(player: Player, materialId: string): number
	local wallet = wallets[player]
	return if wallet then wallet.data.backpack[materialId] or 0 else 0
end

-- What the player lacks for a cost, as text to show them, or nil when they can pay.
function WalletService.shortfall(player: Player, cost: Cost): string?
	local wallet = wallets[player]
	if not wallet then
		return "your data is not loaded"
	end
	if wallet.data.cash < cost.cash then
		return `needs ${cost.cash - wallet.data.cash} more`
	end
	for _, material in MaterialCatalog do
		local missing = (cost.materials[material.id] or 0)
			- (wallet.data.backpack[material.id] or 0)
		if missing > 0 then
			return `needs {missing} more {material.displayName}`
		end
	end
	return nil
end

-- Takes the whole cost, or nothing. Returns false when the player cannot pay.
function WalletService.spend(player: Player, cost: Cost): boolean
	local wallet = wallets[player]
	if not wallet or WalletService.shortfall(player, cost) then
		return false
	end
	wallet.data.cash -= cost.cash
	for id, count in cost.materials do
		add(wallet, id, -count)
	end
	publish(player, wallet)
	return true
end

-- Gives cash and materials. Materials may go over the backpack's limit instead of being lost. Returns
-- false when the player's data is not here.
function WalletService.grant(player: Player, cost: Cost): boolean
	local wallet = wallets[player]
	if not wallet then
		return false
	end
	wallet.data.cash += cost.cash
	for id, count in cost.materials do
		add(wallet, id, count)
	end
	publish(player, wallet)
	return true
end

-- Adds repair kits, or takes them away with a negative count. Returns false when there are not enough.
function WalletService.addRepairKits(player: Player, count: number): boolean
	local wallet = wallets[player]
	if not wallet or wallet.data.repairKits + count < 0 then
		return false
	end
	wallet.data.repairKits += count
	publish(player, wallet)
	return true
end

-- Swaps one thing for another in a single step. Returns why it did not happen, or nil. A trade that
-- would overfill the backpack is refused.
function WalletService.trade(player: Player, takes: Cost, gives: Cost): string?
	local wallet = wallets[player]
	local missing = WalletService.shortfall(player, takes)
	if not wallet or missing then
		return missing
	end
	local before = used(wallet)
	for id, count in takes.materials do
		add(wallet, id, -count)
	end
	for id, count in gives.materials do
		add(wallet, id, count)
	end
	local after = used(wallet)
	-- Someone who is over the limit may still make trades that take up no more space.
	if after > capacity(wallet) and after > before then
		for id, count in gives.materials do
			add(wallet, id, -count)
		end
		for id, count in takes.materials do
			add(wallet, id, count)
		end
		return "you have no room for that"
	end
	wallet.data.cash += gives.cash - takes.cash
	publish(player, wallet)
	return nil
end

-- Swaps materials between two players in a single step. Returns why it did not happen, or nil, and then
-- both have changed. It never yields, so nothing can come between.
function WalletService.exchange(
	one: Player,
	other: Player,
	oneGives: { [string]: number },
	otherGives: { [string]: number }
): string?
	local first, second = wallets[one], wallets[other]
	if one == other or not first or not second then
		return "a player is not ready"
	end
	for _, gives in { oneGives, otherGives } do
		for _, count in gives do
			-- Also false for a number that is not one.
			if not (count > 0 and count % 1 == 0) then
				return "that is not a whole number"
			end
		end
	end
	if
		WalletService.shortfall(one, { cash = 0, materials = oneGives })
		or WalletService.shortfall(other, { cash = 0, materials = otherGives })
	then
		return "somebody no longer has what they offered"
	end
	local usedFirst, usedSecond = used(first), used(second)
	local function move(factor: number)
		for id, count in oneGives do
			add(first, id, -count * factor)
			add(second, id, count * factor)
		end
		for id, count in otherGives do
			add(second, id, -count * factor)
			add(first, id, count * factor)
		end
	end
	move(1)
	local function isOver(wallet: Wallet, before: number): boolean
		local after = used(wallet)
		return after > capacity(wallet) and after > before
	end
	if isOver(first, usedFirst) or isOver(second, usedSecond) then
		move(-1)
		return "somebody has no room for that"
	end
	publish(one, first)
	publish(other, second)
	return nil
end

-- Takes one piece of material that was dug up. Returns false when there is no room.
function WalletService.collect(player: Player, materialId: string): boolean
	local wallet = wallets[player]
	if not wallet then
		return false
	end
	local before = used(wallet)
	add(wallet, materialId, 1)
	local after = used(wallet)
	if after > before and after > capacity(wallet) then
		add(wallet, materialId, -1)
		return false
	end
	publish(player, wallet)
	return true
end

function WalletService.Init()
	NetworkService.bind("DiscardMaterial", function(player: Player, materialId: string)
		local wallet = wallets[player]
		if wallet and wallet.data.backpack[materialId] then
			wallet.data.backpack[materialId] = nil
			publish(player, wallet)
		end
	end)
end

return WalletService
