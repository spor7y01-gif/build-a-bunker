--!strict
-- Experience, stats, the tutorial, achievements, daily rewards, bunker tiers and what is unlocked.
-- Other services report what happened, and this decides what it earns. Clients see attributes on their
-- Player: Xp, TutorialStep, DailyDay, DailyClaims, BunkerTier, BunkerCount, ActiveBunker, Bunker<n>Tier,
-- VisitStartedAt, TutorialSkipped, Stat_<name> and Achievement_<id>, where a finished collection is
-- Achievement_Set_<id>.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BunkerTierCatalog = require(ReplicatedStorage.Shared.Config.BunkerTierCatalog)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local StructureCatalog = require(ReplicatedStorage.Shared.Config.StructureCatalog)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local Progression = require(ReplicatedStorage.Shared.Util.Progression)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local EntitlementService = require(script.Parent.EntitlementService)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local WalletService = require(script.Parent.WalletService)

local SECONDS_PER_DAY = 86400

local ProgressService = { Name = "ProgressService" }

local open: { [Player]: PlayerSchema.PlayerData } = {}
local openedAt: { [Player]: number } = {}
local recordListeners: { (player: Player, stat: string, amount: number) -> () } = {}
local stepListeners: { (player: Player, index: number, step: ProgressionConfig.Step) -> () } = {}

-- Calls `listener` whenever a stat goes up, with how much.
function ProgressService.onRecorded(listener: (player: Player, stat: string, amount: number) -> ())
	table.insert(recordListeners, listener)
end

-- Calls `listener` whenever a player finishes a step of the tutorial. An index of 0 means that they skipped
-- the rest, from this step on.
function ProgressService.onStep(listener: (
	player: Player,
	index: number,
	step: ProgressionConfig.Step
) -> ())
	table.insert(stepListeners, listener)
end

local function today(): number
	return os.time() // SECONDS_PER_DAY
end

local function publish(player: Player, data: PlayerSchema.PlayerData)
	player:SetAttribute("Xp", data.xp)
	player:SetAttribute("TutorialStep", data.tutorialStep)
	player:SetAttribute("TutorialSkipped", if data.tutorialSkippedAt > 0 then true else nil)
	player:SetAttribute("DailyDay", data.daily.lastDay)
	player:SetAttribute("DailyClaims", data.daily.claims)
	player:SetAttribute("BunkerTier", PlayerSchema.activeBunker(data).tier)
	for index, bunker in data.bunkers do
		player:SetAttribute(`Bunker{index}Tier`, bunker.tier)
	end
	for stat, value in data.stats do
		player:SetAttribute(`Stat_{stat}`, value)
	end
	for id in data.achievements do
		player:SetAttribute(`Achievement_{id}`, true)
	end
end

local function give(player: Player, reward: ProgressionConfig.Reward)
	WalletService.grant(player, { cash = reward.cash, materials = reward.materials })
	ProgressService.addXp(player, reward.xp)
end

local function rewardText(reward: ProgressionConfig.Reward): string
	return Progression.costText({ cash = reward.cash, materials = reward.materials })
end

-- Hands out every tutorial step and achievement that the stats now satisfy.
local function settle(player: Player, data: PlayerSchema.PlayerData)
	while true do
		local step = ProgressionConfig.tutorial[data.tutorialStep]
		if not step or (data.stats[step.stat] or 0) < step.goal then
			break
		end
		-- Marked first, so the reward cannot come round again.
		local index = data.tutorialStep
		data.tutorialStep += 1
		give(player, step.reward)
		for _, listener in stepListeners do
			listener(player, index, step)
		end
		NetworkService.notify(player, "Good", `{step.displayName}: +{rewardText(step.reward)}`)
	end
	for _, entry in ProgressionConfig.achievements do
		if not data.achievements[entry.id] and (data.stats[entry.stat] or 0) >= entry.goal then
			data.achievements[entry.id] = true
			give(player, entry.reward)
			NetworkService.notify(
				player,
				"Good",
				`Achievement: {entry.displayName}! +{rewardText(entry.reward)}`
			)
		end
	end
	for _, collection in ProgressionConfig.collections do
		local key = `Set_{collection.id}`
		local complete = not data.achievements[key]
		for _, entry in ProgressionConfig.achievements do
			if entry.collection == collection.id and not data.achievements[entry.id] then
				complete = false
			end
		end
		if complete then
			data.achievements[key] = true
			give(player, collection.reward)
			NetworkService.notify(
				player,
				"Good",
				`{collection.displayName} collection complete! +{rewardText(collection.reward)}`
			)
		end
	end
	publish(player, data)
end

-- Unlocks what the bunker now qualifies for, and shows it to everyone who may build there.
local function refreshUnlocks(player: Player, data: PlayerSchema.PlayerData, quiet: boolean?)
	local layer = data.stats.deepestLayer or 1
	local new: { string } = {}
	local all: { string } = {}
	local collections = EntitlementService.get(player).collections
	for _, structure in StructureCatalog do
		if structure.collection then
			-- Comes and goes with a pass, so it is never written into the save.
			if collections[structure.collection] then
				table.insert(all, structure.id)
			end
			continue
		end
		if structure.trophy then
			if
				not data.unlocks[structure.id]
				and (data.stats[`intact_{structure.trophy}`] or 0) > 0
			then
				data.unlocks[structure.id] = true
				table.insert(new, structure.displayName)
			end
		elseif
			not data.unlocks[structure.id]
			and layer > structure.unlockLayer
			and PlayerSchema.activeBunker(data).tier >= structure.unlockTier
		then
			data.unlocks[structure.id] = true
			table.insert(new, structure.displayName)
		end
		if data.unlocks[structure.id] then
			table.insert(all, structure.id)
		end
	end
	PlotService.setUnlocks(player, all)
	if #new > 0 and not quiet then
		NetworkService.notify(player, "Good", `Unlocked: {table.concat(new, ", ")}`)
	end
end

-- SessionService calls these once the player has a plot, and before their data goes.
function ProgressService.open(player: Player, data: PlayerSchema.PlayerData)
	open[player] = data
	openedAt[player] = os.clock()
	-- Stat_secondsPlayed only counts finished visits, so the profile adds this one.
	player:SetAttribute("VisitStartedAt", Workspace:GetServerTimeNow())
	player:SetAttribute("BunkerCount", #data.bunkers)
	player:SetAttribute("ActiveBunker", data.activeBunker)
	data.stats.bunkerTier = PlayerSchema.bestTier(data)
	data.stats.deepestLayer = math.max(
		data.stats.deepestLayer or 1,
		PlotService.getDeepestLayer(PlotService.getPlotId(player)) + 1
	)
	data.stats.mostStructures = math.max(
		data.stats.mostStructures or 0,
		PlotService.countStructures(PlotService.getPlotId(player))
	)
	refreshUnlocks(player, data, true)
	settle(player, data)
end

function ProgressService.close(player: Player)
	local data = open[player]
	if data then
		-- Counted once, on leaving, so that it does not keep changing the save.
		data.stats.secondsPlayed = ProgressService.getSecondsPlayed(player)
	end
	open[player] = nil
	openedAt[player] = nil
end

-- Over all visits. New players are safe from disasters for a while.
function ProgressService.getSecondsPlayed(player: Player): number
	local data = open[player]
	local since = os.clock() - (openedAt[player] or os.clock())
	return math.floor((if data then data.stats.secondsPlayed or 0 else 0) + since)
end

function ProgressService.getBunkerTier(player: Player): number
	local data = open[player]
	return if data then PlayerSchema.activeBunker(data).tier else 1
end

-- For services that reward something of their own.
function ProgressService.reward(player: Player, reward: ProgressionConfig.Reward)
	if open[player] then
		give(player, reward)
	end
end

function ProgressService.getLevel(player: Player): number
	local data = open[player]
	return if data then (Progression.levelFor(data.xp)) else 1
end

function ProgressService.addXp(player: Player, amount: number)
	local data = open[player]
	if not data or amount <= 0 then
		return
	end
	local before = Progression.levelFor(data.xp)
	data.xp += amount
	local after = Progression.levelFor(data.xp)
	player:SetAttribute("Xp", data.xp)
	if after > before then
		NetworkService.notify(player, "Good", `You are now level {after}`)
	end
end

-- Adds to a stat that counts how often something happened.
function ProgressService.record(player: Player, stat: string, amount: number)
	local data = open[player]
	if data then
		data.stats[stat] = (data.stats[stat] or 0) + amount
		if string.sub(stat, 1, 7) == "intact_" then
			refreshUnlocks(player, data) -- The first one earns a trophy.
		end
		settle(player, data)
		for _, listener in recordListeners do
			listener(player, stat, amount)
		end
	end
end

function ProgressService.getStat(player: Player, stat: string): number
	local data = open[player]
	return if data then data.stats[stat] or 0 else 0
end

-- Raises a stat that remembers the best so far. Returns how much it went up by.
function ProgressService.raise(player: Player, stat: string, value: number): number
	local data = open[player]
	local before = if data then data.stats[stat] or 0 else 0
	if not data or value <= before then
		return 0
	end
	data.stats[stat] = value
	if stat == "deepestLayer" then
		refreshUnlocks(player, data)
	end
	settle(player, data)
	for _, listener in recordListeners do
		listener(player, stat, value - before)
	end
	return value - before
end

-- Whether a bunker's owner has unlocked a structure. Helpers build with the owner's unlocks.
function ProgressService.isUnlocked(owner: Player, structureId: string): boolean
	local data = open[owner]
	local structure = BunkerLayout.structure(structureId)
	if structure and structure.collection then
		return EntitlementService.get(owner).collections[structure.collection] == true
	end
	return data ~= nil and data.unlocks[structureId] == true
end

function ProgressService.getMaxStructures(owner: Player): number
	local data = open[owner]
	return BunkerTierCatalog[if data then PlayerSchema.activeBunker(data).tier else 1].maxStructures
end

local function onUpgradeBunker(player: Player)
	local data = open[player]
	local bunker = if data then PlayerSchema.activeBunker(data) else nil
	if not data or not bunker or not PlotService.getPlotId(player) then
		return
	end
	local tier = BunkerTierCatalog[bunker.tier + 1]
	local function refuse(reason: string)
		NetworkService.notify(player, "Bad", `Can't upgrade: {reason}`)
	end
	if not tier then
		return refuse("your bunker is already the best there is")
	end
	if Progression.levelFor(data.xp) < tier.playerLevel then
		return refuse(`reach level {tier.playerLevel} first`)
	end
	if (data.stats.deepestLayer or 1) < tier.layer then
		return refuse(`dig down to layer {tier.layer} first`)
	end
	local cost = { cash = tier.cash, materials = tier.materials }
	local missing = WalletService.shortfall(player, cost)
	if missing then
		return refuse(missing)
	end
	WalletService.spend(player, cost)
	bunker.tier += 1
	WalletService.refreshCapacity(player)
	PlotService.refreshSign(player)
	NetworkService.notify(player, "Good", `Your bunker is now a {tier.displayName}!`)
	refreshUnlocks(player, data)
	ProgressService.raise(player, "bunkerTier", bunker.tier)
end

local function onClaimDaily(player: Player)
	local data = open[player]
	if not data then
		return
	end
	-- Not "different from today", so a clock that jumps back cannot pay twice.
	if data.daily.lastDay >= today() then
		NetworkService.notify(player, "Bad", "Come back tomorrow for the next one")
		return
	end
	local rewards = ProgressionConfig.dailyRewards
	local reward = rewards[data.daily.claims % #rewards + 1]
	data.daily.lastDay = today()
	data.daily.claims += 1
	give(player, reward)
	publish(player, data)
	NetworkService.notify(player, "Good", `Daily reward: +{rewardText(reward)}`)
end

-- Puts the tutorial away. Nothing in the game depends on it, and it can be taken up again.
local function onSkipTutorial(player: Player)
	local data = open[player]
	local past = #ProgressionConfig.tutorial + 1
	if data and data.tutorialStep < past then
		data.tutorialSkippedAt = data.tutorialStep
		data.tutorialStep = past
		publish(player, data)
		for _, listener in stepListeners do
			listener(player, 0, ProgressionConfig.tutorial[data.tutorialSkippedAt])
		end
	end
end

-- Goes on where the player left off, so no step can be paid twice.
local function onResumeTutorial(player: Player)
	local data = open[player]
	if data and data.tutorialSkippedAt > 0 then
		data.tutorialStep = data.tutorialSkippedAt
		data.tutorialSkippedAt = 0
		settle(player, data)
	end
end

function ProgressService.Init()
	NetworkService.bind("SkipTutorial", onSkipTutorial)
	NetworkService.bind("ResumeTutorial", onResumeTutorial)
	EntitlementService.onChanged(function(player: Player)
		local data = open[player]
		if data then
			refreshUnlocks(player, data, true)
		end
	end)
	NetworkService.bind("UpgradeBunker", onUpgradeBunker)
	NetworkService.bind("ClaimDaily", onClaimDaily)
end

return ProgressService
