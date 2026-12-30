--!strict
-- Loads and saves player data so that only one server uses a save at a time. It has no Roblox types.
-- The store and the clock are passed in, so tests can make both misbehave.
--
-- What is stored is a Record. `lock` names the visit that is using the save, and every autosave renews
-- it. A visit that finds someone else's lock waits, and a visit that has lost its own lock never writes.

local PlayerSchema = require("./PlayerSchema")

type PlayerData = PlayerSchema.PlayerData

export type Record = {
	data: any,
	lock: { visit: string, at: number }?,
	releasedBy: string?, -- The visit that last finished with it.
}

-- Works like UpdateAsync: `transform` may run more than once, and returning nil changes nothing.
-- May yield, and errors when the store cannot be reached.
export type Backend = {
	update: (key: string, transform: (old: Record?) -> Record?, userId: number) -> (),
}

export type Clock = {
	now: () -> number, -- Seconds, the same on every server.
	wait: (seconds: number) -> (),
	random: () -> number,
}

export type Settings = {
	read lockSeconds: number,
	read lockWaitSeconds: number,
	read lockPollSeconds: number,
	read attempts: number,
	read firstRetrySeconds: number,
	read maxRetrySeconds: number,
}

-- "Locked": another server still has it. "Failed": the store did not answer. "Unreadable": the save is
-- damaged or from a newer version. "Cancelled": the player left. Only "Loaded" may ever be saved.
export type LoadStatus = "Loaded" | "Locked" | "Failed" | "Unreadable" | "Cancelled"
-- "Lost": another visit owns the save now, so this one must stop saving.
export type SaveStatus = "Saved" | "Failed" | "Lost"

export type ProfileStore = {
	load: (
		key: string,
		userId: number,
		visit: string,
		newPlayer: () -> PlayerData,
		isWanted: () -> boolean
	) -> (LoadStatus, PlayerData?, string?),
	-- `release` gives up the lock, for when the player leaves.
	save: (
		key: string,
		userId: number,
		visit: string,
		data: PlayerData,
		release: boolean
	) -> (SaveStatus, string?),
}

local ProfileStore = {}

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, child in value do
		result[key] = copy(child)
	end
	return result
end

function ProfileStore.new(backend: Backend, clock: Clock, settings: Settings): ProfileStore
	-- Waits longer after each failure, by a random amount so that servers do not all retry together.
	local function backOff(attempt: number)
		local delay =
			math.min(settings.maxRetrySeconds, settings.firstRetrySeconds * 2 ^ (attempt - 1))
		clock.wait(delay * (0.75 + clock.random() * 0.5))
	end

	local function load(
		key: string,
		userId: number,
		visit: string,
		newPlayer: () -> PlayerData,
		isWanted: () -> boolean
	): (LoadStatus, PlayerData?, string?)
		local giveUpAt = clock.now() + settings.lockWaitSeconds
		local failures = 0
		-- One new player per visit, so that a retry does not change what they start with.
		local fresh: PlayerData? = nil

		while isWanted() do
			local status: LoadStatus = "Failed"
			local data: PlayerData? = nil
			local detail: string? = nil
			local ok, message = pcall(backend.update, key, function(old: Record?): Record?
				-- This may run again after losing a race, so forget the last answer.
				status, data, detail = "Failed", nil, nil
				local now = clock.now()
				if old and type(old) ~= "table" then
					status, detail = "Unreadable", "the save is not a record"
					return nil
				end
				local lock = if old then old.lock else nil
				if lock and lock.visit ~= visit and now - lock.at < settings.lockSeconds then
					status = "Locked"
					return nil
				end

				local loaded: any
				if old then
					loaded = copy(old.data)
					local readable, problem = PlayerSchema.migrate(loaded)
					if not readable then
						status, detail = "Unreadable", problem
						return nil
					end
				else
					fresh = fresh or newPlayer()
					loaded = copy(fresh)
				end
				status, data = "Loaded", loaded
				return {
					data = copy(loaded),
					lock = { visit = visit, at = now },
					releasedBy = if old then old.releasedBy else nil,
				}
			end, userId)

			if not ok then
				failures += 1
				if failures >= settings.attempts then
					return "Failed", nil, tostring(message)
				end
				backOff(failures)
			elseif status == "Locked" then
				if clock.now() >= giveUpAt then
					return "Locked", nil, "another server is still using this save"
				end
				clock.wait(settings.lockPollSeconds)
			else
				return status, data, detail
			end
		end
		-- A failed answer may still have taken the lock. It runs out by itself.
		return "Cancelled", nil, nil
	end

	local function save(
		key: string,
		userId: number,
		visit: string,
		data: PlayerData,
		release: boolean
	): (SaveStatus, string?)
		-- Copied before anything yields, so cash and the bunker are from the same moment.
		local snapshot = copy(data)
		local lastProblem: string? = nil
		for attempt = 1, settings.attempts do
			local status: SaveStatus = "Failed"
			local ok, message = pcall(backend.update, key, function(old: Record?): Record?
				local lock = if old then old.lock else nil
				if not old or not lock or lock.visit ~= visit then
					-- An earlier try can reach the store even though its answer was lost.
					status = if release and old and old.releasedBy == visit then "Saved" else "Lost"
					return nil
				end
				status = "Saved"
				return {
					data = snapshot,
					lock = if release then nil else { visit = visit, at = clock.now() },
					releasedBy = if release then visit else old.releasedBy,
				}
			end, userId)
			if ok then
				return status, nil
			end
			lastProblem = tostring(message)
			if attempt < settings.attempts then
				backOff(attempt)
			end
		end
		return "Failed", lastProblem
	end

	return { load = load, save = save }
end

return ProfileStore
