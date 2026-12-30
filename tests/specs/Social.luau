--!strict
-- Quests, trades, visitors, contests and the small bunkers of the showcase.
local ContestCatalog = require("../../src/shared/Config/ContestCatalog")
local BunkerTierCatalog = require("../../src/shared/Config/BunkerTierCatalog")
local DisasterRules = require("../../src/shared/Util/DisasterRules")
local Miniature = require("../../src/shared/Util/Miniature")
local PlayerSchema = require("../../src/server/Data/PlayerSchema")
local ProgressionConfig = require("../../src/shared/Config/ProgressionConfig")
local QuestCatalog = require("../../src/shared/Config/QuestCatalog")
local QuestRules = require("../../src/shared/Util/QuestRules")
local RemoteDefinitions = require("../../src/shared/Net/RemoteDefinitions")
local SocialConfig = require("../../src/shared/Config/SocialConfig")
local StructureCatalog = require("../../src/shared/Config/StructureCatalog")
local TradeConfig = require("../../src/shared/Config/TradeConfig")
local TradeDeal = require("../../src/shared/Util/TradeDeal")
local VisitRules = require("../../src/shared/Util/VisitRules")

local DAY = 86400

local function visitor(changes: { [string]: any }): VisitRules.Situation
	local now: any = {
		visits = "Everyone",
		friendsBuild = false,
		isOwner = false,
		isFriend = false,
		isBuilder = false,
		isBlocked = false,
	}
	for name, value in changes do
		now[name] = value
	end
	return now
end

return {
	["days and weeks turn over at midnight UTC, weeks on Monday"] = function()
		-- Monday 5 January 1970 was day 4.
		assert(QuestRules.week(4 * DAY) == QuestRules.week(4 * DAY - 1) + 1)
		assert(QuestRules.week(10 * DAY + 5) == QuestRules.week(4 * DAY))
		assert(QuestRules.day(DAY - 1) == 0 and QuestRules.day(DAY) == 1)
		assert(QuestRules.secondsLeftToday(DAY - 1) == 1)
		assert(QuestRules.secondsLeftThisWeek(4 * DAY - 1) == 1)
		assert(QuestRules.secondsLeftThisWeek(4 * DAY) == 7 * DAY)
	end,

	["every day has different kinds of quests, the same for everyone"] = function()
		local seen: { [string]: boolean } = {}
		for day = 20000, 20400 do
			local ids = QuestRules.pick(QuestCatalog.daily, QuestCatalog.dailyCount, day)
			assert(#ids == QuestCatalog.dailyCount)
			assert(
				table.concat(ids)
					== table.concat(
						QuestRules.pick(QuestCatalog.daily, QuestCatalog.dailyCount, day)
					)
			)
			local kinds: { [string]: boolean } = {}
			for _, id in ids do
				local quest = assert(QuestRules.get(id), id)
				assert(not kinds[quest.kind], `two of {quest.kind} on day {day}`)
				kinds[quest.kind] = true
				seen[id] = true
			end
			local weekly = QuestRules.pick(QuestCatalog.weekly, QuestCatalog.weeklyCount, day)
			local others = 0
			for _, id in weekly do
				others += if (QuestRules.get(id) :: any).needsOthers then 1 else 0
				seen[id] = true
			end
			assert(#weekly == QuestCatalog.weeklyCount and others <= 1, "too many need friends")
		end
		for _, list in { QuestCatalog.daily, QuestCatalog.weekly } do
			for _, quest in list do
				assert(seen[quest.id], `{quest.id} never comes up`)
			end
		end
	end,

	["more quests are never ones the player has"] = function()
		local taken = { DigShort = true, SellDaily = true, SurviveDaily = true }
		for seed = 1, 50 do
			local ids = QuestRules.pick(QuestCatalog.daily, 3, seed, taken)
			assert(#ids == 3)
			for _, id in ids do
				assert(not taken[id], id)
			end
		end
	end,

	["quest rewards grow with the bunker, and survive the trip to the client"] = function()
		assert(#QuestCatalog.rewardByTier == #BunkerTierCatalog)
		local quest = QuestCatalog.daily[1]
		local first, last = QuestRules.reward(quest, 1), QuestRules.reward(quest, 99)
		assert(first.cash == quest.reward.cash and last.cash > first.cash)
		local found, progress, done = QuestRules.decode(QuestRules.encode(quest.id, 7, false))
		assert(found == quest and progress == 7 and not done)
		for _, bad in { "", "x", "DigShort:1", "Nope:1:0", 5, nil } :: { any } do
			assert(QuestRules.decode(bad) == nil)
		end
	end,

	["a trade cannot change after somebody agreed"] = function()
		local deal = TradeDeal.new(0)
		assert(TradeDeal.accept(deal, 1, deal.version, 100), "agreed to nothing")
		TradeDeal.set(deal, 1, "Wood", 5, 100)
		local seen = deal.version
		assert(TradeDeal.accept(deal, 2, seen, 100), "agreed at once")
		local later = 100 + TradeConfig.settleSeconds
		assert(TradeDeal.accept(deal, 2, seen, later) == nil)
		assert(not TradeDeal.isAgreed(deal))
		-- The classic trick: take something back once the other has agreed.
		TradeDeal.set(deal, 1, "Wood", 1, later)
		assert(not deal.accepted[2] and TradeDeal.accept(deal, 2, seen, later + 60))
		assert(TradeDeal.accept(deal, 1, deal.version, later + 60) == nil)
		assert(TradeDeal.accept(deal, 2, deal.version, later + 60) == nil)
		assert(TradeDeal.isAgreed(deal))
	end,

	["an offer stays whole and within its limit"] = function()
		local deal = TradeDeal.new(0)
		TradeDeal.set(deal, 1, "Wood", 1e9, 0)
		assert(deal.offers[1].Wood == TradeConfig.mostOfOne)
		TradeDeal.set(deal, 1, "Wood", -5, 0)
		assert(deal.offers[1].Wood == nil and TradeDeal.isEmpty(deal))
		local version = deal.version
		TradeDeal.set(deal, 1, "Wood", 0, 5)
		assert(deal.version == version, "no change is not a change")
	end,

	["the owner decides who comes in and who builds"] = function()
		assert(VisitRules.mayVisit(visitor({})) and not VisitRules.mayBuild(visitor({})))
		assert(not VisitRules.mayVisit(visitor({ visits = "Friends" })))
		assert(VisitRules.mayVisit(visitor({ visits = "Friends", isFriend = true })))
		assert(not VisitRules.mayVisit(visitor({ visits = "Nobody", isFriend = true })))
		-- Someone who may build can always come in.
		assert(VisitRules.mayVisit(visitor({ visits = "Nobody", isBuilder = true })))
		assert(not VisitRules.mayBuild(visitor({ isFriend = true })))
		assert(VisitRules.mayBuild(visitor({ isFriend = true, friendsBuild = true })))
		assert(not VisitRules.mayBuild(visitor({ friendsBuild = true })))
		-- Being sent away beats everything, except owning the place.
		local gone = { isBlocked = true, isBuilder = true, isFriend = true, friendsBuild = true }
		assert(not VisitRules.mayVisit(visitor(gone)) and not VisitRules.mayBuild(visitor(gone)))
		assert(
			VisitRules.mayVisit(visitor({ isOwner = true, isBlocked = true, visits = "Nobody" }))
		)
		-- A choice that no longer exists lets nobody in.
		assert(not VisitRules.mayVisit(visitor({ visits = "Old", isFriend = true })))
	end,

	["cooperation pays a little, and has a limit"] = function()
		assert(DisasterRules.togetherShare(0, false, false) == 0)
		assert(DisasterRules.togetherShare(0, true, false) == 0)
		local one, friend =
			DisasterRules.togetherShare(1, false, false),
			DisasterRules.togetherShare(1, true, false)
		assert(one > 0 and friend > one)
		assert(
			DisasterRules.togetherShare(3, true, true)
				== DisasterRules.togetherShare(50, true, true)
		)
		assert(DisasterRules.togetherShare(50, true, true) <= 0.5)
		local disaster = DisasterRules.get("Blizzard") :: any
		local out = { survived = false, sheltered = false, intact = false, together = 0.5 }
		local alone = { survived = false, sheltered = false, intact = false }
		assert(
			DisasterRules.reward(disaster, 1, out).cash
				== DisasterRules.reward(disaster, 1, alone).cash
		)
	end,

	["contests and collections are complete"] = function()
		for _, contest in ContestCatalog.contests do
			assert(
				contest.least > 0 and contest.seconds > 0 and contest.reward.cash > 0,
				contest.id
			)
		end
		local sizes: { [string]: number } = {}
		for _, entry in ProgressionConfig.achievements do
			sizes[entry.collection] = (sizes[entry.collection] or 0) + 1
		end
		for _, collection in ProgressionConfig.collections do
			assert((sizes[collection.id] or 0) >= 3, collection.id)
			sizes[collection.id] = nil
		end
		assert(next(sizes) == nil, `unknown collection {next(sizes)}`)
	end,

	["trophies are earned, never bought or stronger"] = function()
		local count = 0
		for _, structure in StructureCatalog do
			if structure.trophy then
				count += 1
				assert(DisasterRules.get(structure.trophy) and structure.power == 0, structure.id)
				assert(structure.collection == nil and structure.storageSlots == 0, structure.id)
			end
		end
		assert(count >= 5)
	end,

	["a small model of a bunker joins its floors and has a limit"] = function()
		local function isOpen(x: number, y: number, z: number): boolean
			return y == 1 and z == 3 and x >= 2 and x <= 5
		end
		local boxes = Miniature.boxes(isOpen, 1, {}, 100)
		assert(#boxes == 1 and boxes[1].w == 4 and boxes[1].x == 4 and boxes[1].z == 3.5)
		local all = Miniature.boxes(function(): boolean
			return true
		end, 9, {}, 25)
		assert(#all == 25)
		local x, z, wide, deep = Miniature.bounds(boxes)
		assert(x == 4 and z == 3.5 and wide == 4 and deep == 1)
	end,

	["version 7 gets quests and visitors, and keeps its place in the tutorial"] = function()
		-- Two steps came in between, and no step may be paid twice.
		for before, after in { 1, 2, 3, 4, 5, 8, 10 } do
			local old: any = PlayerSchema.newPlayer(40, "RustyShovel", 3)
			old.version = 7
			old.access, old.quests, old.rated, old.tutorialSkippedAt = nil, nil, nil, nil
			old.tutorialStep = before
			old.stats = { survived_Blizzard = 2, survived_Earthquake = 1, cellsDug = 9 }
			assert(PlayerSchema.migrate(old))
			assert(old.tutorialStep == after, `{before} became {old.tutorialStep}`)
			assert(old.stats.disastersSeen == 2 and old.stats.seen_Blizzard == 1)
			assert(old.cash == 40 and old.access.visits == "Everyone")
			for field in PlayerSchema.newPlayer(0, "RustyShovel", 1) :: any do
				assert(old[field] ~= nil, `missing {field}`)
			end
		end
		assert(#ProgressionConfig.tutorial == 9, "the migration counts on 9 steps")
	end,

	["social messages are checked"] = function()
		local access = RemoteDefinitions.SetAccess.validate
		assert(access("visits", "Friends") and access("friendsBuild", true))
		for _, bad in { "Old", true, 1, {} } :: { any } do
			assert(not access("visits", bad))
		end
		assert(not access("friendsBuild", 1) and not access("cash", true) and not access())
		local offer = RemoteDefinitions.SetTradeOffer.validate
		assert(offer("Wood", 0) and offer("Wood", TradeConfig.mostOfOne))
		for _, bad in { -1, 0.5, 0 / 0, math.huge, "1", TradeConfig.mostOfOne + 1 } :: { any } do
			assert(not offer("Wood", bad))
		end
		local rate = RemoteDefinitions.RateBunker.validate
		assert(rate(-1, 3) and rate(9e9, #SocialConfig.ratings) and not rate(0 / 0, 3))
		assert(not rate(math.huge, 1) and not rate(1, 0 / 0))
		assert(RemoteDefinitions.StartContest.validate("DigRace"))
		assert(not RemoteDefinitions.StartContest.validate("Nope"))
		assert(not RemoteDefinitions.StartContest.validate("DigRace", 1))
		assert(RemoteDefinitions.RequestBoard.validate("Stars", true))
		assert(not RemoteDefinitions.RequestBoard.validate("Stars"))
		assert(not RemoteDefinitions.RequestBoard.validate("Cash", true))
	end,
}
