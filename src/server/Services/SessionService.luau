--!strict
-- Runs each player's visit from join to leave, in a fixed order: load the save, hand it to the
-- services that use it, spawn, save now and then, and save once more on the way out.
--
-- When a save cannot be loaded the player still gets to play, with a new bunker that is never saved, so
-- it cannot replace the real one. The SaveState attribute on their Player tells them: nil is normal,
-- "Unsaved" means nothing from this visit is kept, and "Retrying" means the last save failed.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local SaveConfig = require(ReplicatedStorage.Shared.Config.SaveConfig)
local Guard = require(ReplicatedStorage.Shared.Util.Guard)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local ProfileStore = require(script.Parent.Parent.Data.ProfileStore)
local SaveBackend = require(script.Parent.Parent.Data.SaveBackend)
local BoostService = require(script.Parent.BoostService)
local EntitlementService = require(script.Parent.EntitlementService)
local LookService = require(script.Parent.LookService)
local DisasterState = require(script.Parent.Parent.Disasters.DisasterState)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local ProgressService = require(script.Parent.ProgressService)
local SettingsService = require(script.Parent.SettingsService)
local SpawnService = require(script.Parent.SpawnService)
local ToolService = require(script.Parent.ToolService)
local WalletService = require(script.Parent.WalletService)

type Session = {
	player: Player,
	userId: number,
	key: string,
	visit: string, -- Names this visit in the save's lock.
	data: PlayerSchema.PlayerData?,
	canSave: boolean,
	saving: boolean,
	ended: boolean,
	switching: boolean, -- While another of their bunkers is being opened.
}

local MAX_SEED = 2 ^ 31 - 1
-- How long someone who left in their second bunker waits for Roblox to say that they still have the pass.
local PASS_WAIT_SECONDS = 10

local SessionService = { Name = "SessionService" }

local ready: { [Player]: boolean } = {}
local sessions: { [Player]: Session } = {}
-- Visits whose save may still be locked. The server must not close before this reaches 0.
local unfinished = 0
local store: ProfileStore.ProfileStore
local openedListeners: { (player: Player, data: PlayerSchema.PlayerData) -> () } = {}
local closingListeners: { (player: Player) -> () } = {}

-- Calls `listener` once for each player whose data is in use, before they appear.
function SessionService.onOpened(listener: (player: Player, data: PlayerSchema.PlayerData) -> ())
	table.insert(openedListeners, listener)
end

-- Calls `listener` when a player leaves, while their data and attributes are still there. It may yield, but
-- only what it does before that is sure to see them.
function SessionService.onClosing(listener: (player: Player) -> ())
	table.insert(closingListeners, listener)
end

function SessionService.isReady(player: Player): boolean
	return ready[player] == true
end

function SessionService.getData(player: Player): PlayerSchema.PlayerData?
	local session = sessions[player]
	return if session then session.data else nil
end

local function newPlayer(): PlayerSchema.PlayerData
	return PlayerSchema.newPlayer(
		GameConfig.startingCash,
		GameConfig.startingToolId,
		math.random(MAX_SEED)
	)
end

-- Saves one visit. Only one save per visit runs at a time, so an old one can never land on a newer one.
local function save(session: Session, release: boolean): boolean
	while session.saving do
		task.wait(0.1)
	end
	local data = session.data
	-- An autosave that waited until the player left has nothing more to do.
	if not session.canSave or not data or (session.ended and not release) then
		return false
	end
	-- If this fails, the bunker is saved as it was the last time, which is better than not at all.
	if not release then
		Guard.call("write a bunker back", PlotService.writeBack, session.player)
	end
	session.saving = true
	local status: ProfileStore.SaveStatus, problem: string? = "Failed", "the save stopped early"
	-- `saving` has to be cleared whatever happens, because the save on leaving waits for it.
	Guard.call("save", function()
		status, problem = store.save(session.key, session.userId, session.visit, data, release)
	end)
	session.saving = false

	if status == "Lost" then
		session.canSave = false
		warn(`[SessionService] another server took over the save of {session.player.Name}`)
	elseif status == "Failed" then
		warn(`[SessionService] could not save {session.player.Name}: {problem}`)
	end
	if not session.ended then
		session.player:SetAttribute(
			"SaveState",
			if status == "Lost" then "Unsaved" elseif status == "Failed" then "Retrying" else nil
		)
	end
	return status == "Saved"
end

-- Saves a player who is still here. Returns whether it worked. Yields.
function SessionService.save(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and not session.ended and save(session, false)
end

-- The player and data of somebody whose save is loaded and can be written, or nil when they leave, their
-- save could not be loaded, or the time is up. Yields while the save is still loading.
function SessionService.waitForSaveable(
	userId: number,
	seconds: number
): (Player?, PlayerSchema.PlayerData?)
	local deadline = os.clock() + seconds
	repeat
		local player = Players:GetPlayerByUserId(userId)
		local session = if player then sessions[player] else nil
		if session and session.data then
			if session.canSave and not session.ended then
				return player, session.data
			end
			return nil, nil
		end
		task.wait(0.2)
	until os.clock() > deadline
	return nil, nil
end

-- Opens another of the player's bunkers, and makes it first if it is new. The one they leave is written
-- into their data before the other is read.
local function onOpenBunker(player: Player, index: number)
	local session = sessions[player]
	local data = if session then session.data else nil
	if not session or not data or session.switching or not PlotService.getPlotId(player) then
		return
	end
	if index == data.activeBunker or index < 1 or index > #data.bunkers + 1 then
		return
	end
	-- The first is always theirs, also when a pass ran out while they were in the second.
	if index > 1 and index > EntitlementService.get(player).bunkerSlots then
		return NetworkService.notify(player, "Bad", "Your save has no room for another bunker")
	end
	local phase = DisasterState.phase()
	if phase == "Preparation" or phase == "Active" then
		return NetworkService.notify(player, "Bad", "Wait until the disaster is over")
	end
	session.switching = true
	player:SetAttribute("SwitchingBunker", true)
	if index > #data.bunkers then
		table.insert(data.bunkers, PlayerSchema.newBunker(math.random(MAX_SEED)))
	end
	local before = data.activeBunker
	PlotService.release(player)
	data.activeBunker = index
	local hasPlot = PlotService.assign(player, data.bunkers[index])
	if not hasPlot and not session.ended then
		warn(`[SessionService] could not open bunker {index} of {player.Name}`)
		NetworkService.notify(player, "Bad", "That bunker could not be opened")
		data.activeBunker = before
		PlotService.assign(player, data.bunkers[before])
	end
	if session.ended then
		return -- Left meanwhile, and onLeave has cleaned up.
	end
	-- Ends the count of this visit's time and starts it again, along with everything about the bunker.
	ProgressService.close(player)
	ProgressService.open(player, data)
	SpawnService.sendHome(player)
	session.switching = false
	if not session.ended then
		player:SetAttribute("SwitchingBunker", nil)
	end
end

local function autosave(session: Session)
	-- A random start keeps players, and servers that started together, from all saving at once.
	task.wait(math.random() * SaveConfig.autosaveSeconds)
	while not session.ended and session.canSave do
		save(session, false)
		task.wait(SaveConfig.autosaveSeconds)
	end
end

local function onJoin(player: Player)
	if sessions[player] then
		return
	end
	local session: Session = {
		player = player,
		userId = player.UserId,
		key = SaveBackend.keyFor(player.UserId),
		visit = HttpService:GenerateGUID(false),
		data = nil,
		canSave = false,
		saving = false,
		ended = false,
		switching = false,
	}
	sessions[player] = session
	unfinished += 1

	local status, data, problem = store.load(
		session.key,
		session.userId,
		session.visit,
		newPlayer,
		function(): boolean
			return not session.ended
		end
	)
	if data and data.activeBunker > 1 and not session.ended then
		EntitlementService.waitForFirst(player, PASS_WAIT_SECONDS)
		if not session.ended and data.activeBunker > EntitlementService.get(player).bunkerSlots then
			data.activeBunker = 1 -- The other stays in the save.
		end
	end
	if session.ended then
		-- Left while loading. Nothing changed, but the lock has to go.
		if status == "Loaded" and data then
			session.data = data
			session.canSave = true
			save(session, true)
		end
		unfinished -= 1
		return
	end
	if status ~= "Loaded" or not data then
		warn(`[SessionService] {player.Name} plays without saving. {status}: {problem}`)
		player:SetAttribute("SaveState", "Unsaved")
	end
	local playerData = data or newPlayer()
	session.canSave = status == "Loaded"
	session.data = playerData

	-- Each on its own, so that a mistake in one costs that part and not the whole visit.
	Guard.call("open settings", SettingsService.open, player, playerData)
	Guard.call("open looks", LookService.open, player, playerData)
	Guard.call("open the wallet", WalletService.open, player, playerData)
	Guard.call("open boosts", BoostService.open, player, playerData)
	local hasPlot = false
	Guard.call("open a bunker", function()
		hasPlot = PlotService.assign(player, PlayerSchema.activeBunker(playerData))
	end)
	if session.ended then
		return -- Left while the bunker was being built, and onLeave has cleaned up.
	end
	if not hasPlot then
		warn(`[SessionService] {player.Name} has no plot and joined as a visitor`)
	end
	Guard.call("open progress", ProgressService.open, player, playerData)
	Guard.call("open tools", ToolService.open, player, playerData)
	for _, listener in openedListeners do
		Guard.call("tell that a player is here", listener, player, playerData)
	end
	SpawnService.begin(player)
	task.spawn(autosave, session)
end

local function onLeave(player: Player)
	ready[player] = nil
	local session = sessions[player]
	if not session or session.ended then
		return
	end
	if session.data then
		for _, listener in closingListeners do
			task.spawn(Guard.call, "tell that a player leaves", listener, player)
		end
	end
	session.ended = true
	sessions[player] = nil
	if not session.data then
		return -- Still loading. onJoin sees `ended` and finishes.
	end
	-- Writes the bunker into the data. None of this yields, so nothing can change it afterwards. Whatever
	-- goes wrong in it, the save at the end must still happen.
	Guard.call("write a bunker back", PlotService.writeBack, player)
	Guard.call("close a bunker", PlotService.release, player)
	Guard.call("close settings", SettingsService.close, player)
	Guard.call("close tools", ToolService.close, player)
	Guard.call("close progress", ProgressService.close, player)
	Guard.call("close boosts", BoostService.close, player)
	Guard.call("close looks", LookService.close, player)
	Guard.call("close the wallet", WalletService.close, player)
	save(session, true)
	unfinished -= 1
end

function SessionService.Init()
	store = ProfileStore.new(SaveBackend.open(), {
		now = function(): number
			return os.time()
		end,
		wait = function(seconds: number)
			task.wait(seconds)
		end,
		random = function(): number
			return math.random()
		end,
	}, SaveConfig)

	NetworkService.bind("OpenBunker", onOpenBunker)
	NetworkService.bind("ClientReady", function(player: Player)
		ready[player] = true
		print(`[SessionService] {player.Name} is ready`)
	end)
end

function SessionService.Start()
	Players.PlayerAdded:Connect(onJoin)
	Players.PlayerRemoving:Connect(onLeave)
	for _, player in Players:GetPlayers() do
		task.spawn(onJoin, player)
	end

	game:BindToClose(function()
		for player in table.clone(sessions) do
			task.spawn(onLeave, player)
		end
		local deadline = os.clock() + SaveConfig.shutdownSeconds
		while unfinished > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return SessionService
