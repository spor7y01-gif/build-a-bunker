--!strict
-- Hands out daily and weekly quests, counts them, and pays each one the moment it is done. Nothing has to
-- be claimed, and nothing is lost by staying away: the next visit simply starts with new ones.
--
-- Clients see Quest_D<n>, Quest_W<n> and Quest_X<n> (bought) on their Player, written by QuestRules, and
-- QuestSwapDay, ExtraQuests (how many are open) and NextExtraQuests (the ids that a purchase would add).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local QuestCatalog = require(ReplicatedStorage.Shared.Config.QuestCatalog)
local Guard = require(ReplicatedStorage.Shared.Util.Guard)
local Progression = require(ReplicatedStorage.Shared.Util.Progression)
local QuestRules = require(ReplicatedStorage.Shared.Util.QuestRules)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local NetworkService = require(script.Parent.NetworkService)
local ProgressService = require(script.Parent.ProgressService)
local PurchaseService = require(script.Parent.PurchaseService)
local SessionService = require(script.Parent.SessionService)

local Players = game:GetService("Players")

local ROLL_SECONDS = 20
local MOST_SHOWN = 12

-- How many quests a purchase adds.
local extraCount = 0
for _, offer in MonetizationConfig.offers do
	if offer.reward and offer.reward.kind == "Quests" then
		extraCount = offer.reward.amount
	end
end

local QuestService = { Name = "QuestService" }

local function idsOf(lists: { { PlayerSchema.Quest } }): { [string]: boolean }
	local ids: { [string]: boolean } = {}
	for _, list in lists do
		for _, quest in list do
			ids[quest.id] = true
		end
	end
	return ids
end

-- The quests somebody would get who buys some now. There may be fewer left than were paid for, and then some
-- come twice.
local function nextExtra(data: PlayerSchema.PlayerData, count: number): { string }
	local quests = data.quests
	local seed = QuestRules.day(os.time()) * 31 + #quests.extra + 1
	local taken = idsOf({ quests.daily, quests.extra })
	local ids = QuestRules.pick(QuestCatalog.daily, count, seed, taken)
	while #ids < count do
		for _, id in QuestRules.pick(QuestCatalog.daily, count - #ids, seed + #ids) do
			table.insert(ids, id)
		end
	end
	return ids
end

local function publish(player: Player, data: PlayerSchema.PlayerData)
	local quests = data.quests
	for letter, list in
		{ D = quests.daily, W = quests.weekly, X = quests.extra } :: { [string]: { PlayerSchema.Quest } }
	do
		for i = 1, MOST_SHOWN do
			local quest = list[i]
			player:SetAttribute(
				`Quest_{letter}{i}`,
				if quest then QuestRules.encode(quest.id, quest.progress, quest.done) else nil
			)
		end
	end
	player:SetAttribute("QuestSwapDay", quests.swapDay)
	player:SetAttribute("ExtraQuests", #quests.extra)
	-- The shop names them before anyone pays, so that nobody buys something they cannot see.
	player:SetAttribute("NextExtraQuests", table.concat(nextExtra(data, extraCount), ","))
end

local function fresh(ids: { string }): { PlayerSchema.Quest }
	local list: { PlayerSchema.Quest } = {}
	for _, id in ids do
		table.insert(list, { id = id, progress = 0, done = false })
	end
	return list
end

-- Hands out new ones when the day or the week is over. Never for a day that has passed, so a clock that
-- jumps back cannot pay twice.
local function roll(player: Player, data: PlayerSchema.PlayerData)
	local now = os.time()
	local day, week = QuestRules.day(now), QuestRules.week(now)
	local quests = data.quests
	local changed = false
	if day > quests.day then
		quests.day = day
		quests.daily = fresh(QuestRules.pick(QuestCatalog.daily, QuestCatalog.dailyCount, day))
		changed = true
	end
	if week > quests.week then
		quests.week = week
		quests.weekly = fresh(QuestRules.pick(QuestCatalog.weekly, QuestCatalog.weeklyCount, week))
		changed = true
	end
	if changed then
		publish(player, data)
	end
end

local function advance(player: Player, stat: string, amount: number)
	local data = SessionService.getData(player)
	if not data or amount <= 0 then
		return
	end
	local quests = data.quests
	local finished: { QuestCatalog.Quest } = {}
	local changed = false
	for _, list in { quests.daily, quests.weekly, quests.extra } do
		for _, entry in list do
			local quest = QuestRules.get(entry.id)
			if quest and quest.stat == stat and not entry.done then
				entry.progress = math.min(quest.goal, entry.progress + amount)
				changed = true
				if entry.progress >= quest.goal then
					-- Marked first, so the reward cannot come round again.
					entry.done = true
					table.insert(finished, quest)
				end
			end
		end
	end
	if not changed then
		return
	end
	for i = #quests.extra, 1, -1 do
		if quests.extra[i].done then
			table.remove(quests.extra, i)
		end
	end
	publish(player, data)
	for _, quest in finished do
		local reward = QuestRules.reward(quest, PlayerSchema.bestTier(data))
		ProgressService.reward(player, reward)
		local text = Progression.costText({ cash = reward.cash, materials = reward.materials })
		NetworkService.notify(player, "Good", `Quest done: {quest.displayName}! +{text}`)
		ProgressService.record(player, "questsDone", 1)
	end
end

local function giveExtra(player: Player, count: number): boolean
	local data = SessionService.getData(player)
	if not data then
		return false
	end
	for _, quest in fresh(nextExtra(data, count)) do
		table.insert(data.quests.extra, quest)
	end
	publish(player, data)
	return true
end

-- Once a day, one daily quest can be exchanged for another.
local function onSwap(player: Player, index: number)
	local data = SessionService.getData(player)
	local quest = if data then data.quests.daily[index] else nil
	if not data or not quest then
		return
	end
	local today = QuestRules.day(os.time())
	if quest.done then
		return NetworkService.notify(player, "Bad", "That quest is already done")
	elseif data.quests.swapDay >= today then
		return NetworkService.notify(player, "Bad", "You can swap one quest a day")
	end
	local taken = idsOf({ data.quests.daily, data.quests.extra })
	local id = QuestRules.pick(QuestCatalog.daily, 1, today * 17 + index, taken)[1]
	if id then
		data.quests.swapDay = today
		data.quests.daily[index] = fresh({ id })[1]
		publish(player, data)
	end
end

function QuestService.Init()
	SessionService.onOpened(function(player: Player, data: PlayerSchema.PlayerData)
		roll(player, data)
		publish(player, data)
	end)
	ProgressService.onRecorded(advance)
	NetworkService.bind("SwapQuest", onSwap)
	PurchaseService.setReward(
		"Quests",
		function(player: Player, reward: MonetizationConfig.Reward): boolean
			return giveExtra(player, reward.amount)
		end
	)
end

function QuestService.Start()
	task.spawn(function()
		while true do
			task.wait(ROLL_SECONDS)
			for _, player in Players:GetPlayers() do
				local data = SessionService.getData(player)
				-- Not before the services that count it have it.
				if data and player:GetAttribute("QuestSwapDay") then
					Guard.call("roll quests", roll, player, data)
				end
			end
		end
	end)
end

return QuestService
