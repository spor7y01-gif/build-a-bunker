--!strict
-- Where the scores of every server are kept: one ordered data store for each leaderboard, or memory in an
-- unpublished place in Studio, where data stores do not exist.

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local SaveBackend = require(script.Parent.SaveBackend)

export type Score = { userId: number, score: number }
-- Each of them yields and can fail, so call them in a pcall.
export type Backend = {
	write: (boardId: string, userId: number, score: number) -> (),
	top: (boardId: string, count: number) -> { Score },
	-- At most 100 players at a time.
	of: (boardId: string, userIds: { number }) -> { Score },
}

local BoardBackend = {}

-- Set only while the stand-in is in use. The Studio tests look inside it.
BoardBackend.memory = nil :: { [string]: { [number]: number } }?

local function memoryBackend(): Backend
	local boards: { [string]: { [number]: number } } = {}
	BoardBackend.memory = boards
	local function board(id: string): { [number]: number }
		local scores = boards[id] or {}
		boards[id] = scores
		return scores
	end
	return {
		write = function(boardId: string, userId: number, score: number)
			board(boardId)[userId] = score
		end,
		top = function(boardId: string, count: number): { Score }
			local list: { Score } = {}
			for userId, score in board(boardId) do
				table.insert(list, { userId = userId, score = score })
			end
			table.sort(list, function(a: Score, b: Score): boolean
				return a.score > b.score
			end)
			while #list > count do
				table.remove(list)
			end
			return list
		end,
		of = function(boardId: string, userIds: { number }): { Score }
			local list: { Score } = {}
			for _, userId in userIds do
				local score = board(boardId)[userId]
				if score then
					table.insert(list, { userId = userId, score = score })
				end
			end
			return list
		end,
	}
end

local function dataStoreBackend(): Backend
	-- Studio has its own, so that trying things out never shows up on the real boards.
	local prefix = if RunService:IsStudio() then "StudioBoard" else "Board"
	local function store(boardId: string): OrderedDataStore
		return DataStoreService:GetOrderedDataStore(`{prefix}_{boardId}`)
	end
	return {
		write = function(boardId: string, userId: number, score: number)
			-- The key and the id let Roblox find and delete a player's data when they ask for that.
			store(boardId):SetAsync(SaveBackend.keyFor(userId), score, { userId })
		end,
		top = function(boardId: string, count: number): { Score }
			local list: { Score } = {}
			for _, entry in store(boardId):GetSortedAsync(false, count):GetCurrentPage() do
				local userId = tonumber(string.match(entry.key, "^User_(-?%d+)$"))
				if userId then
					table.insert(list, { userId = userId, score = entry.value })
				end
			end
			return list
		end,
		of = function(boardId: string, userIds: { number }): { Score }
			local keys: { string } = {}
			for _, userId in userIds do
				table.insert(keys, SaveBackend.keyFor(userId))
			end
			local found = (store(boardId) :: any):BatchGetAsync(keys)
			local list: { Score } = {}
			for i, key in keys do
				if found[key] then
					table.insert(list, { userId = userIds[i], score = found[key].value })
				end
			end
			return list
		end,
	}
end

function BoardBackend.open(): Backend
	if RunService:IsStudio() and game.GameId == 0 then
		return memoryBackend()
	end
	return dataStoreBackend()
end

return BoardBackend
