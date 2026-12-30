--!strict
-- Changes settings and comes back to them with real clients, and asks each client whether its interface
-- started. Only in the place built from test.project.json. Start it from the Studio command bar:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "Phase6"))
-- It does not press buttons. docs/DEVELOPMENT_LOG.md lists what to look at by hand.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StudioTestService = game:GetService("StudioTestService")

local SettingsCatalog = require(ReplicatedStorage.Shared.Config.SettingsCatalog)
local Server = ServerScriptService.Server
local MemoryStore = require(Server.Data.MemoryStore)
local SaveBackend = require(Server.Data.SaveBackend)
local SessionService = require(Server.Services.SessionService)
local Harness = require(script.Parent.Harness)

local check = Harness.check
local waitFor = Harness.waitFor
local command = Harness.command

local SCREENS = { "Hud", "Title", "Menu", "Build", "Systems", "Disaster", "Tutorial", "Notices" }

local function checkInterface(player: Player, who: string)
	local seen = Harness.look(player)
	check(`{who} has no errors`, #seen.errors == 0, table.concat(seen.errors, "; "))
	for _, name in SCREENS do
		check(`{who} has the {name} screen`, seen.screens[name] ~= nil)
	end
	check(`{who} starts at the title`, seen.screens.Title == true and seen.screens.Hud == false)
end

local function run()
	local a, b = table.unpack(Harness.waitForPlayers(2))
	check(
		"everyone is ready",
		waitFor(60, function()
			return SessionService.isReady(a) and SessionService.isReady(b)
		end)
	)
	for _, setting in SettingsCatalog do
		check(
			`{setting.id} starts at its default`,
			a:GetAttribute(`Setting_{setting.id}`) == setting.default
		)
	end

	command(a, "SetSetting", "TextSize", 1.15)
	command(a, "SetSetting", "CameraShake", false)
	check("a setting changes", a:GetAttribute("Setting_TextSize") == 1.15)
	check("and a switch", a:GetAttribute("Setting_CameraShake") == false)
	check("only for that player", b:GetAttribute("Setting_TextSize") == 1)

	command(a, "SetSetting", "TextSize", 9)
	command(a, "SetSetting", "CameraShake", "no")
	command(a, "SetSetting", "Cash", 1000000)
	command(a, "SetSetting", "TextSize")
	check("a value that is no choice is refused", a:GetAttribute("Setting_TextSize") == 1.15)
	check("and one of the wrong kind", a:GetAttribute("Setting_CameraShake") == false)
	check("and an unknown setting", a:GetAttribute("Setting_Cash") == nil)
	local data = SessionService.getData(a) :: any
	check("which is not saved either", data.settings.Cash == nil and data.cash == 50)

	checkInterface(a, "a")
	checkInterface(b, "b")

	-- Leaving and coming back
	local memory =
		assert(SaveBackend.memory, "the stand-in store is not in use") :: MemoryStore.MemoryStore
	local key = SaveBackend.keyFor(a.UserId)
	Harness.leave(a)
	check(
		"the lock is given up",
		waitFor(10, function()
			return (memory.read(key) :: any).lock == nil
		end)
	)
	local record = memory.read(key) :: any
	-- Studio gives the next client an id of its own choice, so the save is put under each likely one.
	for candidate = -12, -1 do
		local other = SaveBackend.keyFor(candidate)
		if not memory.read(other) then
			memory.write(other, record)
		end
	end
	StudioTestService:AddPlayers(1)
	local back: Player? = nil
	check(
		"a comes back",
		waitFor(60, function()
			for _, player in Players:GetPlayers() do
				if player ~= b and SessionService.isReady(player) then
					back = player
				end
			end
			return back ~= nil
		end)
	)
	local again = assert(back)
	check("with the same text size", again:GetAttribute("Setting_TextSize") == 1.15)
	check("and the same switch", again:GetAttribute("Setting_CameraShake") == false)
	check("and defaults for the rest", again:GetAttribute("Setting_ShowTips") == true)
	checkInterface(again, "a, back again,")
end

Harness.run("Phase6", run)
