--!strict
-- The only code that talks to Roblox's AnalyticsService. It counts what helps to improve the game: where
-- the tutorial loses people, first upgrades, how disasters go, how far a visit gets and which features are
-- used. It sends nothing a player typed, no names, no positions and nothing about other players, and nothing
-- at all for somebody who turned off "Share game statistics".
--
-- Roblox does not record events from Studio. There they go to `log`, where the tests read them.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local DisasterService = require(script.Parent.DisasterService)
local ProgressService = require(script.Parent.ProgressService)
local SessionService = require(script.Parent.SessionService)

local FIELDS = {
	Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
}
local MOST_LOGGED = 500

-- The first time in a visit that one of these stats goes up, the feature counts as used.
local FEATURES: { [string]: string } = {
	cellsDug = "Digging",
	structuresPlaced = "Building",
	cashEarned = "Selling",
	smelted = "Smelting",
	repairs = "Repairing",
	questsDone = "Quests",
	contestsFinished = "Contests",
	drillsPassed = "Drill",
	tradesDone = "Trading",
	bunkersVisited = "Visiting",
	rescues = "Rescuing",
	coopSurvivals = "Sheltering together",
	raters = "Being rated",
}
-- Sent once in a player's life, when the stat reaches this.
local FIRSTS: { { stat: string, value: number, name: string } } = {
	{ stat = "bunkerTier", value = 2, name = "Bunker" },
	{ stat = "toolsOwned", value = 2, name = "Tool" },
	{ stat = "toolUpgrades", value = 1, name = "Tool level" },
	{ stat = "bestMachine", value = 2, name = "Machine" },
}
local MINUTES = { 1, 5, 10, 20, 40, 60 }

local Telemetry = { Name = "Telemetry" }

export type Event = { player: number, name: string, value: number, fields: { string } }
Telemetry.log = {} :: { Event }

local used: { [Player]: { [string]: boolean } } = {}
local joinedAt: { [Player]: number } = {}

local function allowed(player: Player): boolean
	return player.Parent ~= nil and player:GetAttribute("Setting_ShareStatistics") ~= false
end

local function remember(player: Player, name: string, value: number, fields: { string })
	table.insert(Telemetry.log, {
		player = player.UserId,
		name = name,
		value = value,
		fields = fields,
	})
	if #Telemetry.log > MOST_LOGGED then
		table.remove(Telemetry.log, 1)
	end
end

local function event(player: Player, name: string, value: number, ...: string)
	if not allowed(player) then
		return
	end
	local fields = { ... }
	if RunService:IsStudio() then
		return remember(player, name, value, fields)
	end
	local custom: { [string]: string } = {}
	for i, text in fields do
		custom[FIELDS[i]] = text
	end
	pcall(function()
		AnalyticsService:LogCustomEvent(player, name, value, custom)
	end)
end

local function onStep(player: Player, index: number, step: ProgressionConfig.Step)
	if index == 0 then
		return event(player, "TutorialSkipped", 1, `Step - {step.id}`)
	end
	if not allowed(player) then
		return
	end
	if RunService:IsStudio() then
		return remember(player, "Onboarding", index, { step.id })
	end
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, index, step.id)
	end)
end

local function onRecorded(player: Player, stat: string, amount: number)
	local feature = FEATURES[stat]
	local seen = used[player]
	if feature and seen and not seen[feature] then
		seen[feature] = true
		event(player, "FeatureUsed", 1, `Feature - {feature}`)
	end
	for _, first in FIRSTS do
		local now = if first.stat == stat then ProgressService.getStat(player, stat) else 0
		if now >= first.value and now - amount < first.value then
			event(player, "FirstUpgrade", 1, `Kind - {first.name}`)
		end
	end
end

local function onDisaster(player: Player, result: any)
	event(
		player,
		"DisasterEnded",
		1,
		`Disaster - {result.disasterId}`,
		if not result.survived
			then "Outcome - Knocked out"
			elseif result.protected then "Outcome - Protected"
			elseif result.sheltered then "Outcome - Sheltered"
			else "Outcome - Survived outside"
	)
end

function Telemetry.Init()
	ProgressService.onStep(onStep)
	ProgressService.onRecorded(onRecorded)
	DisasterService.onEnded(onDisaster)
	SessionService.onOpened(function(player: Player)
		used[player] = {}
		joinedAt[player] = os.clock()
	end)
end

function Telemetry.Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		used[player] = nil
		joinedAt[player] = nil
	end)
	-- How far visits get, in steps instead of exact times.
	task.spawn(function()
		local reached: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
		while true do
			task.wait(10)
			for player, at in joinedAt do
				local step = (reached[player] or 0) + 1
				if MINUTES[step] and os.clock() - at >= MINUTES[step] * 60 then
					reached[player] = step
					event(player, "VisitReached", MINUTES[step], `Minutes - {MINUTES[step]}`)
				end
			end
		end
	end)
end

return Telemetry
