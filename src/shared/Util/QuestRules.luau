--!strict
-- Which quests are handed out and what they pay, free of Roblox so that it can be tested.

local ProgressionConfig = require("../Config/ProgressionConfig")
local QuestCatalog = require("../Config/QuestCatalog")

type Quest = QuestCatalog.Quest

local SECONDS_PER_DAY = 86400
-- 1970 began on a Thursday. Weeks start on Monday.
local MONDAY_OFFSET = 3

local QuestRules = {}

local byId: { [string]: Quest } = {}
for _, list in { QuestCatalog.daily, QuestCatalog.weekly } do
	for _, quest in list do
		byId[quest.id] = quest
	end
end

function QuestRules.get(id: any): Quest?
	return byId[id]
end

function QuestRules.day(now: number): number
	return now // SECONDS_PER_DAY
end

function QuestRules.week(now: number): number
	return (now // SECONDS_PER_DAY + MONDAY_OFFSET) // 7
end

function QuestRules.secondsLeftToday(now: number): number
	return SECONDS_PER_DAY - now % SECONDS_PER_DAY
end

function QuestRules.secondsLeftThisWeek(now: number): number
	return ((QuestRules.week(now) + 1) * 7 - MONDAY_OFFSET) * SECONDS_PER_DAY - now
end

-- A list in an order that depends only on `seed`. The same everywhere, unlike math.random.
local function shuffled(list: { Quest }, seed: number): { Quest }
	local order = table.clone(list)
	local state = (seed * 7919 + 104729) % 2147483647
	for i = #order, 2, -1 do
		state = state * 48271 % 2147483647
		local j = state % i + 1
		order[i], order[j] = order[j], order[i]
	end
	return order
end

-- Picks `count` quests for a day or a week. Kinds that are taken are left out while others remain.
function QuestRules.pick(
	list: { Quest },
	count: number,
	seed: number,
	takenIds: { [string]: boolean }?
): { string }
	local kinds: { [string]: boolean } = {}
	local others = 0
	local ids: { string } = {}
	local order = shuffled(list, seed)
	for id in takenIds or {} do
		local quest = byId[id]
		if quest then
			kinds[quest.kind] = true
		end
	end
	-- First by the rules, and then whatever is left, so that there are always enough.
	for pass = 1, 2 do
		for _, quest in order do
			local isFree = not table.find(ids, quest.id)
				and not (takenIds and takenIds[quest.id])
				and not (quest.needsOthers and others > 0)
			if #ids < count and isFree and (pass == 2 or not kinds[quest.kind]) then
				table.insert(ids, quest.id)
				kinds[quest.kind] = true
				others += if quest.needsOthers then 1 else 0
			end
		end
	end
	return ids
end

function QuestRules.reward(quest: Quest, bestTier: number): ProgressionConfig.Reward
	local factors = QuestCatalog.rewardByTier
	local factor = factors[math.clamp(bestTier, 1, #factors)]
	return {
		cash = math.floor(quest.reward.cash * factor),
		xp = math.floor(quest.reward.xp * factor),
		materials = table.clone(quest.reward.materials),
	}
end

-- How a quest travels to the client, in one attribute.
function QuestRules.encode(id: string, progress: number, done: boolean): string
	return `{id}:{progress}:{if done then 1 else 0}`
end

function QuestRules.decode(text: any): (Quest?, number, boolean)
	if type(text) ~= "string" then
		return nil, 0, false
	end
	local id, progress, done = string.match(text, "^(%w+):(%d+):([01])$")
	return if id then byId[id] else nil, tonumber(progress) or 0, done == "1"
end

return QuestRules
