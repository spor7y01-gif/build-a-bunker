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
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local ProfileStore = require(script.Parent.Parent.Data.ProfileStore)
local SaveBackend = require(script.Parent.Parent.Data.SaveBackend)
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
}

local MAX_SEED = 2 ^ 31 - 1

local SessionService = { Name = "SessionService" }

local ready: { [Player]: boolean } = {}
local sessions: { [Player]: Session } = {}
-- Visits whose save may still be locked. The server must not close before this reaches 0.
local unfinished = 0
local store: ProfileStore.ProfileStore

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
	session.saving = true
	if not release then
		PlotService.writeBack(session.player)
	end
	local status, problem = store.save(session.key, session.userId, session.visit, data, release)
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

	SettingsService.open(player, playerData)
	WalletService.open(player, playerData)
	local hasPlot = PlotService.assign(player, playerData.bunkers[1])
	if session.ended then
		return -- Left while the bunker was being built, and onLeave has cleaned up.
	end
	if not hasPlot then
		warn(`[SessionService] {player.Name} has no plot and joined as a visitor`)
	end
	ProgressService.open(player, playerData)
	ToolService.open(player, playerData)
	SpawnService.begin(player)
	task.spawn(autosave, session)
end

local function onLeave(player: Player)
	ready[player] = nil
	local session = sessions[player]
	if not session or session.ended then
		return
	end
	session.ended = true
	sessions[player] = nil
	if not session.data then
		return -- Still loading. onJoin sees `ended` and finishes.
	end
	-- Writes the bunker into the data. None of this yields, so nothing can change it afterwards.
	PlotService.release(player)
	SettingsService.close(player)
	ToolService.close(player)
	ProgressService.close(player)
	WalletService.close(player)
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
