--!strict
-- Leaderboards over every server. Each player's scores are written now and then and when they leave, and
-- a board is read only when somebody looks at it, so the data stores see little traffic. The board of this
-- server alone needs none of this: clients make it from attributes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")

local LeaderboardConfig = require(ReplicatedStorage.Shared.Config.LeaderboardConfig)
local Guard = require(ReplicatedStorage.Shared.Util.Guard)
local Ranking = require(ReplicatedStorage.Shared.Util.Ranking)
local BoardBackend = require(script.Parent.Parent.Data.BoardBackend)
local NetworkService = require(script.Parent.NetworkService)
local SessionService = require(script.Parent.SessionService)

type Cached = { entries: { Ranking.Ranked }, at: number }

local WRITE_SECONDS = 300
local FRESH_SECONDS = 120
local FRIENDS_FRESH_SECONDS = 300
local SHOWN = 50
local MOST_FRIENDS = 100 -- What one request may ask for.
local NAMES_AT_ONCE = 100

local LeaderboardService = { Name = "LeaderboardService" }

local backend: BoardBackend.Backend
local written: { [Player]: { [string]: number } } = {}
local boards: { [string]: Cached } = {}
local names: { [number]: string } = {}
local reading: { [string]: boolean } = {}

local function write(player: Player)
	-- Somebody who plays without their save would replace their real score with a small one.
	if not SessionService.getData(player) or player:GetAttribute("SaveState") == "Unsaved" then
		return
	end
	local userId = player.UserId
	local last = written[player] or {}
	written[player] = last
	-- Read before anything yields, because the attributes go with the player.
	local due: { [string]: number } = {}
	for _, board in LeaderboardConfig do
		local score = player:GetAttribute(board.attribute)
		if type(score) == "number" and score > 0 and score ~= last[board.id] then
			due[board.id] = math.floor(score)
		end
	end
	for boardId, score in due do
		local ok, problem = pcall(backend.write, boardId, userId, score)
		if ok then
			last[boardId] = score
		else
			warn(`[LeaderboardService] could not write {boardId}: {problem}`)
		end
	end
end

-- Display names for ids, some of which may be missing. Yields.
local function learnNames(scores: { BoardBackend.Score })
	local missing: { number } = {}
	for _, entry in scores do
		local player = Players:GetPlayerByUserId(entry.userId)
		if player then
			names[entry.userId] = player.DisplayName
		elseif not names[entry.userId] and entry.userId > 0 and #missing < NAMES_AT_ONCE then
			table.insert(missing, entry.userId)
		end
	end
	if #missing > 0 then
		local ok, infos = pcall(function(): any
			return UserService:GetUserInfosByUserIdsAsync(missing)
		end)
		for _, info in if ok then infos else {} do
			names[info.Id] = info.DisplayName
		end
	end
end

local function rank(scores: { BoardBackend.Score }): { Ranking.Ranked }
	learnNames(scores)
	local entries: { Ranking.Entry } = {}
	for _, entry in scores do
		table.insert(entries, {
			userId = entry.userId,
			name = names[entry.userId] or "A player",
			score = entry.score,
		})
	end
	return Ranking.sort(entries)
end

local function friendIds(player: Player): { number }
	local ids: { number } = { player.UserId }
	local ok, found = pcall(function(): any
		return (player :: any):GetFriendsWhoPlayedAsync()
	end)
	for _, userId in if ok then found else {} do
		if #ids < MOST_FRIENDS then
			table.insert(ids, userId)
		end
	end
	return ids
end

local function onRequest(player: Player, boardId: string, friendsOnly: boolean)
	local key = if friendsOnly then `{boardId}:{player.UserId}` else boardId
	local cached = boards[key]
	local fresh = if friendsOnly then FRIENDS_FRESH_SECONDS else FRESH_SECONDS
	if (not cached or os.clock() - cached.at > fresh) and not reading[key] then
		reading[key] = true
		local ok, result = pcall(function(): { Ranking.Ranked }
			return rank(
				if friendsOnly
					then backend.of(boardId, friendIds(player))
					else backend.top(boardId, SHOWN)
			)
		end)
		reading[key] = nil
		if ok then
			cached = { entries = result, at = os.clock() }
			boards[key] = cached
		else
			warn(`[LeaderboardService] could not read {boardId}: {result}`)
		end
	else
		-- Somebody else is already reading it.
		while reading[key] do
			task.wait(0.2)
		end
		cached = boards[key]
	end
	-- An old board is better than none.
	NetworkService.tell(
		player,
		"Board",
		boardId,
		friendsOnly,
		if cached then cached.entries else nil
	)
end

function LeaderboardService.Init()
	backend = BoardBackend.open()
	NetworkService.bind("RequestBoard", onRequest)
end

function LeaderboardService.Start()
	-- Not on PlayerRemoving, because by then the player's data may be gone already.
	SessionService.onClosing(function(player: Player)
		write(player)
		written[player] = nil
		for _, board in LeaderboardConfig do
			boards[`{board.id}:{player.UserId}`] = nil
		end
	end)
	task.spawn(function()
		while true do
			task.wait(WRITE_SECONDS)
			for _, player in Players:GetPlayers() do
				Guard.call("write scores", write, player)
			end
		end
	end)
end

-- Writes at once, for tests. Yields.
LeaderboardService.write = write

return LeaderboardService
