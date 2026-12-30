--!strict
-- Trading materials between two players who stand near each other. Both offers live here, on the server.
-- Clients only ask to change their own side, and agree to a version that they have seen. The swap itself is
-- one step in WalletService, so nothing can be lost or made twice.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TradeConfig = require(ReplicatedStorage.Shared.Config.TradeConfig)
local Guard = require(ReplicatedStorage.Shared.Util.Guard)
local Progression = require(ReplicatedStorage.Shared.Util.Progression)
local TradeDeal = require(ReplicatedStorage.Shared.Util.TradeDeal)
local DisasterState = require(script.Parent.Parent.Disasters.DisasterState)
local EligibilityService = require(script.Parent.EligibilityService)
local NetworkService = require(script.Parent.NetworkService)
local ProgressService = require(script.Parent.ProgressService)
local RequestService = require(script.Parent.RequestService)
local SessionService = require(script.Parent.SessionService)
local WalletService = require(script.Parent.WalletService)

type Trade = { players: { Player }, deal: TradeDeal.Deal }

local WATCH_SECONDS = 1

local TradeService = { Name = "TradeService" }

local trades: { [Player]: Trade } = {} -- The same trade under both players.

local function position(player: Player): Vector3?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health > 0 then
		return character:GetPivot().Position
	end
	return nil
end

-- Why this player cannot trade at all right now.
local function problemOf(player: Player): string?
	if not SessionService.getData(player) or player:GetAttribute("SwitchingBunker") then
		return `{player.DisplayName} is not ready`
	elseif not EligibilityService.canTrade(player) then
		return `trading is not available for {player.DisplayName}`
	elseif player:GetAttribute("SaveState") ~= nil then
		-- What they give away would come back with their next visit.
		return `{player.DisplayName}'s game is not being saved right now`
	elseif ProgressService.getLevel(player) < TradeConfig.minLevel then
		return `{player.DisplayName} needs level {TradeConfig.minLevel} first`
	end
	return nil
end

local function problemBetween(one: Player, other: Player): string?
	local phase = DisasterState.phase()
	if phase == "Preparation" or phase == "Active" then
		return "wait until the disaster is over"
	end
	local problem = problemOf(one) or problemOf(other)
	if problem then
		return problem
	end
	local here, there = position(one), position(other)
	if not here or not there or (here - there).Magnitude > TradeConfig.reachStuds then
		return "stand next to each other"
	end
	return nil
end

local function publish(trade: Trade)
	local deal = trade.deal
	for side, player in trade.players do
		local otherSide = 3 - side
		local partner = trade.players[otherSide]
		NetworkService.tell(player, "TradeState", {
			partnerUserId = partner.UserId,
			partnerName = partner.DisplayName,
			mine = deal.offers[side],
			theirs = deal.offers[otherSide],
			iAgreed = deal.accepted[side],
			theyAgreed = deal.accepted[otherSide],
			version = deal.version,
			readyAt = Workspace:GetServerTimeNow() + TradeDeal.settling(deal, os.clock()),
		})
	end
end

local function finish(trade: Trade, message: string, kind: "Good" | "Bad")
	for _, player in trade.players do
		if trades[player] == trade then
			trades[player] = nil
		end
	end
	for _, player in trade.players do
		NetworkService.tell(player, "TradeState", nil)
		NetworkService.notify(player, kind, message)
	end
end

local function carryOut(trade: Trade)
	local one, other = trade.players[1], trade.players[2]
	local problem = problemBetween(one, other)
		or WalletService.exchange(one, other, trade.deal.offers[1], trade.deal.offers[2])
	if problem then
		return finish(trade, `The trade did not happen: {problem}`, "Bad")
	end
	finish(trade, "Trade complete!", "Good")
	-- Both at once, so that a crash cannot leave one of them with the old and the new.
	for _, player in trade.players do
		ProgressService.record(player, "tradesDone", 1)
		task.spawn(SessionService.save, player)
	end
end

local function onRequest(player: Player, userId: number)
	local other = Players:GetPlayerByUserId(userId)
	if not other or other == player then
		return
	end
	local function problem(): string?
		if trades[player] or trades[other] then
			return "one of you is already trading"
		end
		return problemBetween(player, other)
	end
	local first = problem()
	if first then
		return NetworkService.notify(player, "Bad", `Can't trade: {first}`)
	end
	RequestService.ask(player, other, "Trade", "", function()
		local now = problem()
		if now then
			NetworkService.notify(player, "Bad", `Can't trade: {now}`)
			NetworkService.notify(other, "Bad", `Can't trade: {now}`)
			return
		end
		local trade: Trade = { players = { player, other }, deal = TradeDeal.new(os.clock()) }
		trades[player] = trade
		trades[other] = trade
		publish(trade)
	end)
end

local function sideOf(player: Player): (Trade?, number)
	local trade = trades[player]
	return trade, if trade and trade.players[2] == player then 2 else 1
end

local function onSetOffer(player: Player, materialId: string, count: number)
	local trade, side = sideOf(player)
	if trade and Progression.material(materialId) then
		-- Never more than they have, though it is checked again at the end.
		local most = WalletService.count(player, materialId)
		TradeDeal.set(trade.deal, side, materialId, math.min(count, most), os.clock())
		publish(trade)
	end
end

local function onAccept(player: Player, version: number)
	local trade, side = sideOf(player)
	if not trade then
		return
	end
	local problem = TradeDeal.accept(trade.deal, side, version, os.clock())
	if problem then
		NetworkService.notify(player, "Bad", `Not yet: {problem}`)
		return publish(trade)
	end
	if TradeDeal.isAgreed(trade.deal) then
		carryOut(trade)
	else
		publish(trade)
	end
end

-- Ends a trade that can no longer happen.
local function watch(trade: Trade)
	local problem = problemBetween(trade.players[1], trade.players[2])
	if not problem and os.clock() - trade.deal.changedAt > TradeConfig.idleSeconds then
		problem = "nothing happened for a while"
	end
	if problem then
		finish(trade, `Trade ended: {problem}`, "Bad")
	end
end

function TradeService.Init()
	NetworkService.bind("RequestTrade", onRequest)
	NetworkService.bind("SetTradeOffer", onSetOffer)
	NetworkService.bind("AcceptTrade", onAccept)
	NetworkService.bind("CancelTrade", function(player: Player)
		local trade = trades[player]
		if trade then
			finish(trade, `{player.DisplayName} ended the trade`, "Bad")
		end
	end)
end

function TradeService.Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		local trade = trades[player]
		if trade then
			finish(trade, `{player.DisplayName} left`, "Bad")
		end
	end)
	task.spawn(function()
		while true do
			task.wait(WATCH_SECONDS)
			local seen: { [Trade]: boolean } = {}
			for _, trade in table.clone(trades) do
				if not seen[trade] then
					seen[trade] = true
					Guard.call("watch a trade", watch, trade)
				end
			end
		end
	end)
end

return TradeService
