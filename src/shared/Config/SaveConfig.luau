--!strict
-- How player data is saved.

return table.freeze({
	storeName = "PlayerData",
	-- Studio tests on a published place use their own store, so they never touch real players.
	studioStoreName = "PlayerDataStudio",

	autosaveSeconds = 120,
	-- Another server may take over a save whose server has been silent this long. Keep it well above
	-- autosaveSeconds, because each autosave renews the lock.
	lockSeconds = 420,
	-- How long a joining player waits for another server to finish saving.
	lockWaitSeconds = 40,
	lockPollSeconds = 4,

	attempts = 4,
	firstRetrySeconds = 1,
	maxRetrySeconds = 8,
	-- Roblox closes a server 30 seconds after it starts to shut down.
	shutdownSeconds = 27,

	-- Longest the server works on loading a bunker before it lets a frame pass.
	loadSliceSeconds = 0.004,
})
