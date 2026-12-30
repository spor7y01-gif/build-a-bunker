--!strict
-- Selling, buying and smelting. The server works out where the player stands, and that decides the
-- price: the Sell Box in their own bunker pays a little less than the exchange in the hub.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local MaterialCatalog = require(ReplicatedStorage.Shared.Config.MaterialCatalog)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Progression = require(ReplicatedStorage.Shared.Util.Progression)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local ProgressService = require(script.Parent.ProgressService)
local WalletService = require(script.Parent.WalletService)

local FLAT = Vector3.new(1, 0, 1)

local EconomyService = { Name = "EconomyService" }

local function refuse(player: Player, reason: string)
	NetworkService.notify(player, "Bad", `Can't do that: {reason}`)
end

local function livingPosition(player: Player): Vector3?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health > 0 then
		return character:GetPivot().Position
	end
	return nil
end

-- Whether the player stands at a hub station that is open.
function EconomyService.isAt(player: Player, stationId: string): boolean
	local position = livingPosition(player)
	for _, station in WorldConfig.stations do
		if position and station.id == stationId and station.isOpen then
			local offset = (position - Vector3.new(station.x, 0, station.z)) * FLAT
			return offset.Magnitude <= EconomyConfig.stationReachStuds
		end
	end
	return false
end

local function atSellBox(player: Player): boolean
	local position = livingPosition(player)
	local plotId = PlotService.getPlotId(player)
	if not position or not plotId then
		return false
	end
	local cell = WorldConfig.sellBoxCell
	local box = PlotSpace.cellFrame(plotId, cell.x, cell.y, cell.z).Position
	return (position - box).Magnitude <= EconomyConfig.sellBoxReachStuds
end

-- The share of the full price where the player stands, or nil when they cannot sell there.
local function sellRate(player: Player): number?
	if EconomyService.isAt(player, "ResourceExchange") then
		return EconomyConfig.exchangeRate
	end
	return if atSellBox(player) then EconomyConfig.sellBoxRate else nil
end

local function sell(player: Player, counts: { [string]: number })
	local rate = sellRate(player)
	if not rate then
		return refuse(player, "go to your Sell Box or the Resource Exchange")
	end
	-- Added up before rounding, so selling one at a time never pays more.
	local full, dug, pieces = 0, 0, 0
	for _, material in MaterialCatalog do
		local count = counts[material.id] or 0
		full += material.sellPrice * count
		pieces += count
		-- Resources can be bought, so buying and selling them must not count as earning.
		if material.group == "Haul" then
			dug += material.sellPrice * count
		end
	end
	local cash = math.floor(full * rate)
	if cash <= 0 then
		return refuse(
			player,
			if pieces > 0 then "that is worth nothing here" else "nothing to sell"
		)
	end
	local problem = WalletService.trade(
		player,
		{ cash = 0, materials = counts },
		{ cash = cash, materials = {} }
	)
	if problem then
		return refuse(player, problem)
	end
	NetworkService.notify(player, "Good", `Sold {pieces} for ${cash}`)
	if dug > 0 then
		ProgressService.record(player, "cashEarned", math.max(1, math.floor(dug * rate)))
	end
end

local function onSellMaterial(player: Player, materialId: string, count: number)
	if Progression.material(materialId) then
		sell(player, { [materialId] = math.min(count, WalletService.count(player, materialId)) })
	end
end

-- Sells all rock and ore. Resources are kept, because they are for building.
local function onSellHaul(player: Player)
	local counts: { [string]: number } = {}
	for _, material in MaterialCatalog do
		local count = WalletService.count(player, material.id)
		if material.group == "Haul" and count > 0 then
			counts[material.id] = count
		end
	end
	sell(player, counts)
end

local function onBuyMaterial(player: Player, materialId: string, count: number)
	local material = Progression.material(materialId)
	if not material or material.buyPrice <= 0 then
		return
	end
	if not EconomyService.isAt(player, "ResourceExchange") then
		return refuse(player, "go to the Resource Exchange first")
	end
	local cash = material.buyPrice * count
	local problem = WalletService.trade(
		player,
		{ cash = cash, materials = {} },
		{ cash = 0, materials = { [materialId] = count } }
	)
	if problem then
		return refuse(player, problem)
	end
	NetworkService.notify(player, "Good", `Bought {count} {material.displayName} for ${cash}`)
end

local function onRefine(player: Player, recipeId: string, count: number)
	local recipe = Progression.recipe(recipeId)
	if not recipe then
		return
	end
	if not EconomyService.isAt(player, "ResourceExchange") then
		return refuse(player, "go to the Resource Exchange first")
	end
	local takes, gives = {}, {}
	for id, each in recipe.takes do
		takes[id] = each * count
	end
	for id, each in recipe.gives do
		gives[id] = each * count
	end
	local problem = WalletService.trade(
		player,
		{ cash = 0, materials = takes },
		{ cash = 0, materials = gives }
	)
	if problem then
		return refuse(player, problem)
	end
	NetworkService.notify(
		player,
		"Good",
		`You made {Progression.costText({ cash = 0, materials = gives })}`
	)
	ProgressService.record(player, "smelted", count)
end

function EconomyService.Init()
	NetworkService.bind("SellMaterial", onSellMaterial)
	NetworkService.bind("SellHaul", onSellHaul)
	NetworkService.bind("BuyMaterial", onBuyMaterial)
	NetworkService.bind("Refine", onRefine)
end

return EconomyService
