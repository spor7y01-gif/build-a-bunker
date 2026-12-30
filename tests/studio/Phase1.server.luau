--!strict
-- Plays through Phase 1 with real clients. Only in the place built from test.project.json. Start it
-- from the Studio command bar:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "Phase1"))

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local StudioTestService = game:GetService("StudioTestService")
local Workspace = game:GetService("Workspace")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local Server = ServerScriptService.Server
local PlotService = require(Server.Services.PlotService)
local SessionService = require(Server.Services.SessionService)
local WorldService = require(Server.Services.WorldService)
local Harness = require(script.Parent.Harness)

local check = Harness.check
local waitFor = Harness.waitFor
local command = Harness.command
local position = Harness.position
local countParts = Harness.countParts

local function onOwnPad(player: Player): boolean
	local at = position(player)
	local pad = PlotService.getSpawn(player).Position
	return at ~= nil and (at - pad).Magnitude < 9 and at.Y > 1
end

local function run()
	local a, b, c = table.unpack(Harness.waitForPlayers(3))
	check(
		"each spawns on their own plot",
		waitFor(40, function()
			return onOwnPad(a) and onOwnPad(b) and onOwnPad(c)
		end)
	)
	check(
		"clients report ready",
		waitFor(20, function()
			return SessionService.isReady(a)
				and SessionService.isReady(b)
				and SessionService.isReady(c)
		end)
	)
	local plotA = PlotService.getPlotId(a) :: number
	local plotB = PlotService.getPlotId(b) :: number
	local plotC = PlotService.getPlotId(c) :: number
	check("plots are different", plotA ~= plotB and plotB ~= plotC and plotA ~= plotC)

	local state = (ReplicatedStorage :: any).PlotStates[tostring(plotA)] :: Configuration
	check("owner is published", state:GetAttribute("OwnerUserId") == a.UserId)

	-- Permissions
	check("owner digs", PlotService.dig(a, plotA, 7, 1, 11))
	local ok, reason = PlotService.dig(b, plotA, 7, 1, 12)
	check("visitor cannot dig", not ok and reason == "no permission", reason)
	command(b, "SetBuilder", b.UserId, true)
	command(b, "SetBuilder", a.UserId, true)
	check("visitor cannot let themselves in", not PlotService.canBuild(b, plotA))
	check("b's own grant works on b's plot only", PlotService.canBuild(a, plotB))
	command(a, "SetBuilder", b.UserId, "yes")
	command(a, "SetBuilder", 0 / 0, true)
	command(a, "SetBuilder", 123456, true)
	command(a, "SetBuilder")
	check("malformed grants change nothing", not PlotService.canBuild(b, plotA))
	command(a, "SetBuilder", b.UserId, true)
	check(
		"owner lets b build",
		waitFor(5, function()
			return PlotService.canBuild(b, plotA)
		end)
	)
	check("c still cannot build", not PlotService.canBuild(c, plotA))
	check("b digs on a's plot", PlotService.dig(b, plotA, 7, 1, 12))
	check("protected cell stays", not PlotService.dig(a, plotA, 7, 2, 7))
	check(
		"bad cells are refused",
		not PlotService.dig(a, plotA, 0 / 0, 1, 1) and not PlotService.dig(a, 99, 7, 1, 13)
	)
	command(a, "SetBuilder", b.UserId, false)
	check(
		"owner takes it back",
		waitFor(5, function()
			return not PlotService.canBuild(b, plotA)
		end)
	)
	command(a, "SetBuilder", b.UserId, true)

	-- Visiting: b walks from outside a's gate into the starter room.
	local origin = PlotService.getSpawn(a).CFrame -- Faces the entrance.
	local characterB = b.Character :: Model
	characterB:PivotTo(origin * CFrame.new(0, 3.5, 16))
	local humanoidB = characterB:FindFirstChildOfClass("Humanoid") :: Humanoid
	local arrived = false
	for _, forward in { -6, -20, -44 } do
		local goal = (origin * CFrame.new(0, 0, forward)).Position
		arrived = waitFor(12, function()
			humanoidB:MoveTo(goal)
			local at = characterB:GetPivot().Position
			return ((at - goal) * Vector3.new(1, 0, 1)).Magnitude < 2
		end)
	end
	local inside = characterB:GetPivot().Position
	local plotId, cell = PlotService.locate(inside)
	check("b walks into a's starter room", arrived and plotId == plotA and cell ~= nil, cell)

	-- Respawning
	local humanoidC = (c.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	local before = c.Character
	humanoidC.Health = 0
	check(
		"c respawns after dying",
		waitFor(15, function()
			return c.Character ~= before and onOwnPad(c)
		end)
	)
	before = c.Character;
	(c.Character :: Model):PivotTo(CFrame.new(0, -480, 0))
	check(
		"c respawns after falling out of the world",
		waitFor(25, function()
			return c.Character ~= before and onOwnPad(c)
		end)
	)

	-- Leaving
	local bunker = (SessionService.getData(a) :: any).bunkers[1]
	Harness.leave(a)
	check("bunker was written back to save data", #bunker.excavated > 0)
	check("plot is vacant again", state:GetAttribute("OwnerUserId") == 0)
	check("permission is cleared", state:GetAttribute(`Builder_{b.UserId}`) == nil)
	check("bunker is removed", not WorldService.getFolder():FindFirstChild(`Bunker{plotA}`))
	local at = position(b)
	check(
		"b was moved out safely",
		at and at.Y > 1 and (at - WorldService.getHubSpawn().Position).Magnitude < 15,
		at
	)

	StudioTestService:AddPlayers(1)
	check(
		"a new player gets the free plot",
		waitFor(40, function()
			for _, player in Players:GetPlayers() do
				if PlotService.getPlotId(player) == plotA and onOwnPad(player) then
					return true
				end
			end
			return false
		end)
	)
	check("no digging is left over", not PlotService.dig(b, plotA, 7, 1, 13))

	-- A full server. Studio allows 8 clients, so stand-ins hold the other plots.
	local bots: { any } = {}
	for i = 1, #WorldConfig.plots - 3 do
		local bot: any = { UserId = -1000 - i, Name = `Bot{i}`, DisplayName = `Bot {i}` }
		table.insert(bots, bot)
		check(
			`stand-in {i} gets a plot`,
			PlotService.assign(bot, { seed = 1, excavated = "", layout = "", tier = 1 })
		)
	end
	local extra: any = { UserId = -2000, Name = "Extra", DisplayName = "Extra" }
	check(
		"a 13th player gets none",
		not PlotService.assign(extra, { seed = 1, excavated = "", layout = "", tier = 1 })
	)
	check("and would spawn in the hub", PlotService.getSpawn(extra) == WorldService.getHubSpawn())
	Harness.note(`parts with every plot owned: {countParts(Workspace)}`)
	local frames, started = 0, os.clock()
	while os.clock() - started < 5 do
		RunService.Heartbeat:Wait()
		frames += 1
	end
	Harness.note(`server heartbeat: {math.round(frames / 5)} per second`)
	for _, bot in bots do
		PlotService.release(bot)
	end
	local bunkers = 0
	for _, child in WorldService.getFolder():GetChildren() do
		if string.match(child.Name, "^Bunker%d") then
			bunkers += 1
		end
	end
	check("released plots are cleaned up", bunkers == 3, bunkers)
end

Harness.run("Phase1", run)
