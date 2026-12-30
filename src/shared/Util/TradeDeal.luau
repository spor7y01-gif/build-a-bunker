--!strict
-- One trade between two players: what each puts in, and when it is agreed. It knows nothing about what
-- they own. TradeService checks that when the trade is carried out. A side is 1 or 2.

local TradeConfig = require("../Config/TradeConfig")

export type Offer = { [string]: number }
export type Deal = {
	offers: { Offer },
	accepted: { boolean },
	-- Goes up with every change. Agreeing names the version that was seen, so nobody can agree to
	-- something that changed while their message was on its way.
	version: number,
	changedAt: number,
}

local TradeDeal = {}

function TradeDeal.new(now: number): Deal
	return { offers = { {}, {} }, accepted = { false, false }, version = 1, changedAt = now }
end

-- Sets how much of a material one side gives. Any change takes back both agreements.
function TradeDeal.set(deal: Deal, side: number, materialId: string, count: number, now: number)
	local wanted = math.clamp(math.floor(count), 0, TradeConfig.mostOfOne)
	if (deal.offers[side][materialId] or 0) == wanted then
		return
	end
	deal.offers[side][materialId] = if wanted > 0 then wanted else nil
	deal.accepted = { false, false }
	deal.version += 1
	deal.changedAt = now
end

function TradeDeal.isEmpty(deal: Deal): boolean
	return next(deal.offers[1]) == nil and next(deal.offers[2]) == nil
end

-- Seconds until the trade can be agreed to.
function TradeDeal.settling(deal: Deal, now: number): number
	return math.max(0, deal.changedAt + TradeConfig.settleSeconds - now)
end

-- Returns why this side cannot agree, or nil when it now has.
function TradeDeal.accept(deal: Deal, side: number, version: number, now: number): string?
	if version ~= deal.version then
		return "the offer has just changed"
	elseif TradeDeal.isEmpty(deal) then
		return "nothing is offered yet"
	elseif TradeDeal.settling(deal, now) > 0 then
		return "take a moment to look at it first"
	end
	deal.accepted[side] = true
	return nil
end

function TradeDeal.isAgreed(deal: Deal): boolean
	return deal.accepted[1] and deal.accepted[2]
end

return TradeDeal
