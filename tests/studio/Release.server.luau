--!strict
-- What goes wrong before a release: cheating clients, players who may not trade, undo as a way to get
-- something for nothing, services that fail, and leaving at a bad moment. Only in the place built from
-- test.project.json. Start it from the Studio command bar:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "Release"))
-- It takes about four minutes. The errors in the output that say "on purpose" belong to it.

local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Server = ServerScriptService.Server
local MemoryStore = require(Server.Data.MemoryStore)
local SaveBackend = require(Server.Data.SaveBackend)
local DisasterState = require(Server.Disasters.DisasterState)
local DisasterService = require(Server.Services.DisasterService)
local EligibilityService = require(Server.Services.EligibilityService)
local PlotService = require(Server.Services.PlotService)
local ProgressService = require(Server.Services.ProgressService)
local SessionService = require(Server.Services.SessionService)
local ToolService = require(Server.Services.ToolService)
local WalletService = require(Server.Services.WalletService)
local Harness = require(script.Parent.Harness)

local check = Harness.check
local waitFor = Harness.waitFor
local command = Harness.command

local BROKEN = "broken on purpose"
local SHORT = { preparation = 2, active = 4, recovery = 2 }

local function dataOf(player: Player): any
	return SessionService.getData(player)
end

local function stat(player: Player, name: string): number
	return dataOf(player).stats[name] or 0
end

local function received(player: Player, name: string): any
	return (Harness.look(player) :: any).received[name]
end

local function idOf(plotId: number, structureId: string): number
	for _, placement in PlotService.getPlacements(plotId) do
		if placement.structureId == structureId then
			return placement.id
		end
	end
	return -1
end

-- Errors of this server that are not on purpose.
local function serverErrors(): { string }
	local errors = {}
	for _, entry in LogService:GetLogHistory() do
		if
			entry.messageType == Enum.MessageType.MessageError
			and not string.find(entry.message, BROKEN, 1, true)
			and string.find(entry.message, "Server", 1, true)
		then
			table.insert(errors, entry.message)
		end
	end
	return errors
end

local function testFlood(a: Player, c: Player)
	local before = {
		cash = dataOf(c).cash,
		xp = dataOf(c).xp,
		tools = #dataOf(c).purchaseIds,
		theirs = dataOf(a).cash,
		structures = PlotService.countStructures(PlotService.getPlotId(a)),
	}
	command(c, "Flood")
	task.wait(2)
	check("a flood of nonsense gives no cash", dataOf(c).cash <= before.cash, dataOf(c).cash)
	check("no experience", dataOf(c).xp == before.xp)
	check("no purchase", #dataOf(c).purchaseIds == before.tools)
	check("and costs others nothing", dataOf(a).cash == before.theirs)
	check(
		"nor their bunker",
		PlotService.countStructures(PlotService.getPlotId(a)) == before.structures
	)
	check("the cheater is still in the game", c.Parent == Players and dataOf(c) ~= nil)
	local errors = serverErrors()
	check("and no handler broke", #errors == 0, table.concat(errors, "; "))
end

local function testUndo(a: Player)
	local plot = PlotService.getPlotId(a) :: number
	(a.Character :: Model):PivotTo(PlotSpace.cellFrame(plot, 7, 1, 9))
	WalletService.grant(a, { cash = 5000, materials = { Wood = 10 } })
	task.wait(1)

	local cash, placed = dataOf(a).cash, stat(a, "structuresPlaced")
	command(a, "PlaceStructure", "Stool", plot, 7, 1, 8, 0)
	local id = idOf(plot, "Stool")
	check("a stool stands", id > 0)
	local paid = cash - dataOf(a).cash
	check("and costs something", paid > 0, paid)
	command(a, "UndoBuild")
	check("undo gives all of it back", dataOf(a).cash == cash and idOf(plot, "Stool") == -1)
	for _ = 1, 3 do
		command(a, "PlaceStructure", "Stool", plot, 7, 1, 8, 0)
		command(a, "UndoBuild")
	end
	check(
		"placing the same again and again counts once",
		stat(a, "structuresPlaced") == placed + 1,
		stat(a, "structuresPlaced") - placed
	)

	command(a, "PlaceStructure", "Stool", plot, 7, 1, 8, 0)
	id = idOf(plot, "Stool")
	PlotService.damageStructure(plot, id, 10000)
	check("the stool breaks", PlotService.getCondition(plot, id) < 0.35)
	cash = dataOf(a).cash
	command(a, "UndoBuild")
	check("undo does not pay for what broke", dataOf(a).cash == cash and idOf(plot, "Stool") == id)
	PlotService.repairAll(a, plot)

	-- Selling at the limit, filling the place, and then taking the sale back
	command(a, "SellStructure", plot, id)
	check("the stool is sold", idOf(plot, "Stool") == -1)
	local real = ProgressService.getMaxStructures
	ProgressService.getMaxStructures = function(): number
		return PlotService.countStructures(plot)
	end
	command(a, "UndoBuild")
	check("undoing a sale cannot go over the limit", idOf(plot, "Stool") == -1)
	ProgressService.getMaxStructures = real
end

local function standTogether(a: Player, b: Player)
	local hub = CFrame.new(0, 5, 40);
	(a.Character :: Model):PivotTo(hub);
	(b.Character :: Model):PivotTo(hub * CFrame.new(6, 0, 0))
	task.wait(1)
end

local function testPolicy(a: Player, b: Player)
	local answers: { [Player]: any } = {}
	EligibilityService.pretend(function(player: Player): any
		local answer = answers[player]
		return if answer == "error" then error(BROKEN) else answer
	end)
	local yes, no = { IsPaidItemTradingAllowed = true }, { IsPaidItemTradingAllowed = false }
	local function set(forA: any, forB: any)
		answers[a], answers[b] = forA, forB
		EligibilityService.refresh(a)
		EligibilityService.refresh(b)
	end
	ProgressService.addXp(a, 3000)
	ProgressService.addXp(b, 3000)
	WalletService.grant(a, { cash = 0, materials = { Wood = 10 } })
	standTogether(a, b)
	for name, pair in
		{
			["the one who asks may not"] = { no, yes },
			["the other may not"] = { yes, no },
			["Roblox does not answer"] = { yes, "error" },
			["the answer makes no sense"] = { yes, {} },
		} :: { [string]: { any } }
	do
		set(pair[1], pair[2])
		command(a, "RequestTrade", b.UserId)
		task.wait(2)
		check(`no trade when {name}`, received(b, "SocialRequest") == nil)
	end
	check("the client knows", b:GetAttribute("CanTrade") == false)

	set(yes, yes)
	command(a, "RequestTrade", b.UserId)
	local request = received(b, "SocialRequest")
	check("a trade when both may", request ~= nil)
	if not request then
		return
	end
	command(b, "AnswerRequest", request.id, true)
	check("it opens", received(a, "TradeState") ~= nil)
	local wood = WalletService.count(a, "Wood")
	command(a, "SetTradeOffer", "Wood", 5)
	set(yes, no)
	check(
		"it ends when one may no longer",
		waitFor(5, function()
			return received(a, "TradeState") == nil
		end)
	)
	check("and nothing changes hands", WalletService.count(a, "Wood") == wood)
	set(yes, yes)
end

local function disaster(name: string): boolean
	waitFor(20, function()
		return DisasterState.phase() == "Calm"
	end)
	if not DisasterService.request(name, SHORT) then
		return false
	end
	local started = waitFor(10, function()
		return DisasterState.phase() ~= "Calm"
	end)
	return started and waitFor(30, function()
		return DisasterState.phase() == "Calm"
	end)
end

local function testDisasters(a: Player, b: Player)
	local reward = ProgressService.reward
	ProgressService.reward = function(player: Player, what: any)
		if player == a then
			error(BROKEN)
		end
		reward(player, what)
	end
	for _, player in { a, b } do
		dataOf(player).stats.secondsPlayed = 7200
	end
	local before = stat(b, "disastersSurvived")
	check("a disaster runs", disaster("Thunderstorm"))
	ProgressService.reward = reward
	check(
		"one player's trouble costs the others nothing",
		stat(b, "disastersSurvived") == before + 1
	)
	local first = received(b, "DisasterResult")
	check("they get their result", first ~= nil and first.rewardText ~= nil)

	local module = (require)(Server.Disasters.Earthquake) :: any
	local step = module.Step
	module.Step = function()
		error(BROKEN)
	end
	check("a broken disaster still ends", disaster("Earthquake"))
	module.Step = step
	check("and the next one comes", disaster("Blizzard"))
	check("everything is calm again", a:GetAttribute("DisasterStatus") == nil)
end

local function testLeaving(a: Player, b: Player, c: Player)
	local memory = assert(SaveBackend.memory) :: MemoryStore.MemoryStore

	-- In the middle of a trade
	standTogether(a, b)
	task.wait(1)
	local wood = WalletService.count(a, "Wood")
	WalletService.grant(b, { cash = 321, materials = {} })
	local cash, key = dataOf(b).cash, SaveBackend.keyFor(b.UserId)
	-- With services that fail on the way out
	local close, writeBack = ToolService.close, PlotService.writeBack
	ToolService.close = function()
		error(BROKEN)
	end
	PlotService.writeBack = function()
		error(BROKEN)
	end
	SessionService.onClosing(function()
		error(BROKEN)
	end)
	check("a save with a broken bunker still works", SessionService.save(a))
	Harness.leave(b)
	check(
		"who leaves is saved, whatever fails",
		waitFor(15, function()
			local record = memory.read(key) :: any
			return record and record.lock == nil and record.data.cash == cash
		end)
	)
	ToolService.close, PlotService.writeBack = close, writeBack
	check("the other keeps what they had", WalletService.count(a, "Wood") == wood)

	-- During a disaster
	key = SaveBackend.keyFor(c.UserId)
	waitFor(20, function()
		return DisasterState.phase() == "Calm"
	end)
	check("one more disaster", DisasterService.request("FlashFlood", SHORT))
	waitFor(20, function()
		return DisasterState.phase() == "Active"
	end)
	local plot = PlotService.getPlotId(c)
	Harness.leave(c)
	check(
		"leaving in a disaster saves",
		waitFor(15, function()
			local record = memory.read(key) :: any
			return record and record.lock == nil
		end)
	)
	check("and frees the plot", PlotService.getOwner(plot) == nil)
	check(
		"and the disaster goes on without them",
		waitFor(30, function()
			return DisasterState.phase() == "Calm"
		end)
	)
	check("autosaving works afterwards", SessionService.save(a))
end

local function run()
	local a, b, c = table.unpack(Harness.waitForPlayers(3))
	check(
		"everyone is ready",
		waitFor(60, function()
			for _, player in { a, b, c } do
				if not SessionService.isReady(player) or not Harness.position(player) then
					return false
				end
			end
			return true
		end)
	)
	-- What Roblox itself says about a test player. Only for the report.
	Harness.note(`     CanTrade from Roblox: {a:GetAttribute("CanTrade")}`)
	testFlood(a, c)
	testUndo(a)
	testPolicy(a, b)
	testDisasters(a, b)
	testLeaving(a, b, c)
	local errors = serverErrors()
	check("the server has no other errors", #errors == 0, table.concat(errors, "; "))
	local seen = Harness.look(a)
	check(`{a.Name} has no errors`, #seen.errors == 0, table.concat(seen.errors, "; "))
end

Harness.run("Release", run)
