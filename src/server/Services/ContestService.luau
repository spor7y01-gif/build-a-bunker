--!strict
-- Short contests that players start when they like, and the practice drill. Nobody is ever entered without
-- pressing Join. Clients read the contest as attributes on ReplicatedStorage.Contest (Phase, ContestId,
-- EndsAt and Leader), and on their own Player ContestScore while they are in it, and DrillPhase and
-- DrillEndsAt during a drill.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ContestCatalog = require(ReplicatedStorage.Shared.Config.ContestCatalog)
local Guard = require(ReplicatedStorage.Shared.Util.Guard)
local Progression = require(ReplicatedStorage.Shared.Util.Progression)
local Ranking = require(ReplicatedStorage.Shared.Util.Ranking)
local DisasterState = require(script.Parent.Parent.Disasters.DisasterState)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local ProgressService = require(script.Parent.ProgressService)

type Contest = ContestCatalog.Contest

local STEP_SECONDS = 0.5

local ContestService = { Name = "ContestService" }

local current: Contest? = nil
local isCounting = false
local restsUntil = 0
local scores: { [Player]: number } = {}
local drills: { [Player]: boolean } = {}

local published = Instance.new("Configuration")
published.Name = "Contest"
published:SetAttribute("Phase", "Idle")

-- "Idle", "Joining", "Running" or "Resting".
local function setPhase(phase: string, seconds: number?)
	published:SetAttribute("ContestId", if current then current.id else nil)
	published:SetAttribute(
		"EndsAt",
		if seconds then Workspace:GetServerTimeNow() + seconds else nil
	)
	published:SetAttribute("Phase", phase)
end

local function publishLeader()
	local best: Player? = nil
	for player, score in scores do
		if score > 0 and (not best or score > scores[best]) then
			best = player
		end
	end
	published:SetAttribute("Leader", if best then `{best.DisplayName}: {scores[best]}` else nil)
end

local function join(player: Player)
	if not scores[player] then
		scores[player] = 0
		player:SetAttribute("ContestScore", 0)
	end
end

local function settle(contest: Contest)
	local entries: { Ranking.Entry } = {}
	local byId: { [number]: Player } = {}
	local scored = 0
	for player, score in scores do
		byId[player.UserId] = player
		table.insert(entries, { userId = player.UserId, name = player.DisplayName, score = score })
		scored += if score > 0 then 1 else 0
	end
	local ranked = Ranking.sort(entries)
	for _, place in ranked do
		local player = byId[place.userId]
		player:SetAttribute("ContestScore", nil)
		local rewardText: string? = nil
		local won = place.rank == 1 and place.score > 0 and scored > 1
		local improved = ProgressService.raise(player, `best_{contest.id}`, place.score) > 0
		if place.score >= contest.least then
			local cash, xp = contest.reward.cash, contest.reward.xp
			local materials = table.clone(contest.reward.materials)
			if won then
				cash += contest.winnerReward.cash
				xp += contest.winnerReward.xp
				for id, count in contest.winnerReward.materials do
					materials[id] = (materials[id] or 0) + count
				end
			end
			ProgressService.reward(player, { cash = cash, xp = xp, materials = materials })
			ProgressService.record(player, "contestsFinished", 1)
			if won then
				ProgressService.record(player, "contestsWon", 1)
			end
			rewardText =
				`{Progression.costText({ cash = cash, materials = materials })} and {xp} XP`
		end
		NetworkService.tell(player, "ContestResult", {
			contestId = contest.id,
			places = ranked,
			rank = place.rank,
			score = place.score,
			isBest = improved,
			best = ProgressService.getStat(player, `best_{contest.id}`),
			rewardText = rewardText,
		})
	end
end

local function run(contest: Contest)
	setPhase("Joining", ContestCatalog.joinSeconds)
	task.wait(ContestCatalog.joinSeconds)
	if next(scores) ~= nil then
		isCounting = true
		setPhase("Running", contest.seconds)
		task.wait(contest.seconds)
		isCounting = false
		-- If this fails, the next contest must still be able to start.
		Guard.call("settle a contest", settle, contest)
	end
	table.clear(scores)
	published:SetAttribute("Leader", nil)
	restsUntil = os.clock() + ContestCatalog.restSeconds
	current = nil
	setPhase("Resting", ContestCatalog.restSeconds)
	task.wait(ContestCatalog.restSeconds)
	if not current then
		setPhase("Idle")
	end
end

local function onStart(player: Player, contestId: string)
	local phase = DisasterState.phase()
	if current then
		return NetworkService.notify(player, "Bad", "A contest is already on")
	elseif os.clock() < restsUntil then
		return NetworkService.notify(
			player,
			"Bad",
			"Catch your breath. The next one can start soon"
		)
	elseif phase == "Preparation" or phase == "Active" then
		return NetworkService.notify(player, "Bad", "Wait until the disaster is over")
	end
	for _, contest in ContestCatalog.contests do
		if contest.id == contestId then
			current = contest
			join(player)
			task.spawn(run, contest)
			for _, other in Players:GetPlayers() do
				if other ~= player then
					NetworkService.notify(
						other,
						"Good",
						`{player.DisplayName} starts a {contest.displayName}. Join in Menu, Challenges`
					)
				end
			end
			return
		end
	end
end

local function isSealed(player: Player): (boolean, number?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return false, nil
	end
	local plotId, cell = PlotService.locate(character:GetPivot().Position)
	local report = if plotId and cell then PlotService.getReport(plotId) else nil
	if not cell or not report then
		return false, nil
	end
	return report.isSealed(cell.X, cell.Y, cell.Z), plotId
end

-- A disaster without the disaster: get behind a closed door in time and stay there.
local function drill(player: Player)
	local function phase(name: string?, seconds: number?)
		player:SetAttribute(
			"DrillEndsAt",
			if seconds then Workspace:GetServerTimeNow() + seconds else nil
		)
		player:SetAttribute("DrillPhase", name)
	end
	-- Waits, and returns early once `isDone`. False when a real disaster or the player ends it.
	local function through(seconds: number, isDone: () -> boolean): boolean
		local deadline = os.clock() + seconds
		while os.clock() < deadline and not isDone() do
			if not player.Parent or DisasterState.phase() ~= "Calm" then
				return false
			end
			task.wait(STEP_SECONDS)
		end
		return true
	end

	phase("Warning", ContestCatalog.drillWarningSeconds)
	local goesOn = through(ContestCatalog.drillWarningSeconds, function(): boolean
		return (isSealed(player))
	end)
	local passed = goesOn and (isSealed(player))
	if passed then
		phase("Hold", ContestCatalog.drillHoldSeconds)
		goesOn = through(ContestCatalog.drillHoldSeconds, function(): boolean
			return not isSealed(player)
		end)
		passed = goesOn and (isSealed(player))
	end
	drills[player] = nil
	if not player.Parent then
		return
	end
	phase(nil, nil)
	if passed then
		NetworkService.notify(player, "Good", "Drill passed! Do the same when the siren is real")
		ProgressService.record(player, "drillsPassed", 1)
	elseif goesOn then
		NetworkService.notify(
			player,
			"Bad",
			"Not quite. Go down the stairs, close a Blast Door behind you and stay there"
		)
	else
		NetworkService.notify(player, "Bad", "The drill is off. This one is real!")
	end
end

local function onDrill(player: Player)
	if drills[player] then
		return
	elseif DisasterState.phase() ~= "Calm" then
		return NetworkService.notify(player, "Bad", "Wait until the disaster is over")
	elseif isSealed(player) then
		return NetworkService.notify(player, "Bad", "Go outside first, so that you can practice")
	end
	drills[player] = true
	task.spawn(function()
		Guard.call("drill", drill, player)
		drills[player] = nil
	end)
end

function ContestService.Init()
	published.Parent = ReplicatedStorage
	ProgressService.onRecorded(function(player: Player, stat: string, amount: number)
		if isCounting and current and current.stat == stat and scores[player] then
			scores[player] += amount
			player:SetAttribute("ContestScore", scores[player])
			publishLeader()
		end
	end)
	NetworkService.bind("StartContest", onStart)
	NetworkService.bind("JoinContest", function(player: Player)
		if current and not isCounting then
			join(player)
		else
			NetworkService.notify(player, "Bad", "There is no contest to join right now")
		end
	end)
	NetworkService.bind("StartDrill", onDrill)
end

function ContestService.Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		scores[player] = nil
	end)
	-- The step of the tutorial about a shut door.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				Guard.call("look for shut doors", function()
					if ProgressService.getStat(player, "roomsSealed") == 0 then
						local sealed, plotId = isSealed(player)
						if sealed and plotId == PlotService.getPlotId(player) then
							ProgressService.raise(player, "roomsSealed", 1)
						end
					end
				end)
			end
		end
	end)
end

return ContestService
