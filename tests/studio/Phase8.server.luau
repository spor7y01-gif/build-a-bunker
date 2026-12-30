--!strict
-- Visits, permissions, ratings, trades, quests, rescues, contests and the tutorial, with real clients and
-- with attempts to cheat. Only in the place built from test.project.json. Start it from the Studio
-- command bar:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "Phase8"))
-- It takes about five minutes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StudioTestService = game:GetService("StudioTestService")

local ContestCatalog = require(ReplicatedStorage.Shared.Config.ContestCatalog)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local QuestCatalog = require(ReplicatedStorage.Shared.Config.QuestCatalog)
local SocialConfig = require(ReplicatedStorage.Shared.Config.SocialConfig)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local QuestRules = require(ReplicatedStorage.Shared.Util.QuestRules)
local Server = ServerScriptService.Server
local BoardBackend = require(Server.Data.BoardBackend)
local MemoryStore = require(Server.Data.MemoryStore)
local SaveBackend = require(Server.Data.SaveBackend)
local Marketplace = require(Server.Monetization.Marketplace)
local DisasterService = require(Server.Services.DisasterService)
local EligibilityService = require(Server.Services.EligibilityService)
local EntitlementService = require(Server.Services.EntitlementService)
local LeaderboardService = require(Server.Services.LeaderboardService)
local PlotService = require(Server.Services.PlotService)
local ProgressService = require(Server.Services.ProgressService)
local RescueService = require(Server.Services.RescueService)
local SessionService = require(Server.Services.SessionService)
local ShowcaseService = require(Server.Services.ShowcaseService)
local Telemetry = require(Server.Services.Telemetry)
local WalletService = require(Server.Services.WalletService)
local Harness = require(script.Parent.Harness)

local check = Harness.check
local waitFor = Harness.waitFor
local command = Harness.command

local SCREENS = { "TradeWindow", "Request", "Challenge", "Down", "Tutorial" }

local function dataOf(player: Player): any
	return SessionService.getData(player)
end

local function stat(player: Player, name: string): number
	return dataOf(player).stats[name] or 0
end

-- The last message of this name that a client got.
local function received(player: Player, name: string): any
	return (Harness.look(player) :: any).received[name]
end

local function goToCell(player: Player, plotId: number, x: number, y: number, z: number)
	(player.Character :: Model):PivotTo(PlotSpace.cellFrame(plotId, x, y, z))
end

local function isUnder(player: Player, plotId: number): boolean
	local position = Harness.position(player)
	if not position then
		return false
	end
	local at, cell = PlotService.locate(position)
	return at == plotId and cell ~= nil
end

local function count(plotId: number, structureId: string): number
	local found = 0
	for _, placement in PlotService.getPlacements(plotId) do
		found += if placement.structureId == structureId then 1 else 0
	end
	return found
end

local function idOf(plotId: number, structureId: string): number
	for _, placement in PlotService.getPlacements(plotId) do
		if placement.structureId == structureId then
			return placement.id
		end
	end
	return -1
end

local function total(a: Player, b: Player, id: string): number
	return WalletService.count(a, id) + WalletService.count(b, id)
end

local function logged(player: Player, name: string, field: string?): number
	local found = 0
	for _, event in Telemetry.log do
		if
			event.player == player.UserId
			and event.name == name
			and (not field or table.find(event.fields, field))
		then
			found += 1
		end
	end
	return found
end

local function testTutorial(c: Player)
	check("everyone starts at the first step", dataOf(c).tutorialStep == 1)
	local cash = dataOf(c).cash
	command(c, "SkipTutorial")
	check("the tutorial can be skipped", c:GetAttribute("TutorialSkipped") == true)
	check("for nothing", dataOf(c).cash == cash)
	check("the skip is counted", logged(c, "TutorialSkipped") == 1)
	command(c, "SkipTutorial")
	check("once", logged(c, "TutorialSkipped") == 1)
	command(c, "ResumeTutorial")
	check("and it can be taken up again", dataOf(c).tutorialStep == 1)
	local first = ProgressionConfig.tutorial[1]
	ProgressService.record(c, first.stat, first.goal)
	check("the first step pays", dataOf(c).tutorialStep == 2)
	cash = dataOf(c).cash
	command(c, "SkipTutorial")
	command(c, "ResumeTutorial")
	command(c, "ResumeTutorial")
	check("no step pays twice", dataOf(c).tutorialStep == 2 and dataOf(c).cash == cash)
	check("the step is in the funnel", logged(c, "Onboarding", first.id) == 1)
end

local function testVisits(a: Player, b: Player, plotA: number)
	goToCell(b, plotA, 7, 1, 7)
	command(b, "PlaceStructure", "Stool", plotA, 7, 1, 8, 0)
	check("a visitor cannot build", count(plotA, "Stool") == 0)
	check("but may look around", isUnder(b, plotA))
	command(b, "RateBunker", a.UserId, 3)
	check("rating needs a proper look", stat(a, "stars") == 0)
	command(a, "RateBunker", a.UserId, 3)
	check("nobody rates themselves", stat(a, "stars") == 0)

	command(b, "SetAccess", "visits", "Nobody")
	check("a choice is only for one's own bunker", dataOf(a).access.visits == "Everyone")
	command(b, "SetAccess", "visits", "Everyone")
	command(b, "SetAccess", "cash", 999)
	check("nothing else can be set", dataOf(b).access.cash == nil)

	-- Building with permission
	command(a, "SetBuilder", b.UserId, true)
	command(b, "PlaceStructure", "Stool", plotA, 7, 1, 8, 0)
	check("a helper can build", count(plotA, "Stool") == 1)
	command(b, "SellStructure", plotA, idOf(plotA, "BunkBed"))
	check("but not take away what the owner has", count(plotA, "BunkBed") == 1)
	command(b, "SellStructure", plotA, idOf(plotA, "Stool"))
	check("only their own", count(plotA, "Stool") == 0)
	command(b, "SetAccess", "helpersRemove", true)
	command(b, "SellStructure", plotA, idOf(plotA, "BunkBed"))
	check("and cannot allow it to themselves", count(plotA, "BunkBed") == 1)
	command(a, "SetBuilder", b.UserId, false)

	-- Private
	command(a, "SetAccess", "visits", "Nobody")
	check(
		"a private bunker sends visitors to the gate",
		waitFor(5, function()
			return Harness.position(b) ~= nil and not isUnder(b, plotA)
		end)
	)
	command(b, "VisitBunker", plotA)
	goToCell(b, plotA, 7, 1, 7)
	check(
		"however they come in",
		waitFor(5, function()
			return Harness.position(b) ~= nil and not isUnder(b, plotA)
		end)
	)
	command(a, "SetBuilder", b.UserId, true)
	goToCell(b, plotA, 7, 1, 7)
	task.wait(2)
	check("whoever is invited may stay", isUnder(b, plotA))
	command(a, "SetBuilder", b.UserId, false)
	command(a, "SetAccess", "visits", "Everyone")
	command(a, "SetBlocked", b.UserId, true)
	goToCell(b, plotA, 7, 1, 7)
	check(
		"someone sent away stays out",
		waitFor(5, function()
			return not isUnder(b, plotA)
		end)
	)
	command(a, "SetBlocked", b.UserId, false)

	-- A look around, and stars
	goToCell(b, plotA, 7, 1, 7)
	check(
		"a look around is noticed",
		waitFor(SocialConfig.rateAfterSeconds + 8, function()
			return b:GetAttribute(`Toured_{a.UserId}`) == true
		end)
	)
	check("and counts once as a visit", stat(b, "bunkersVisited") == 1)
	command(b, "RateBunker", a.UserId, 2)
	check("stars arrive", stat(a, "stars") == 2 and stat(a, "raters") == 1)
	command(b, "RateBunker", a.UserId, 3)
	command(b, "RateBunker", a.UserId, 3)
	check("a new rating replaces the old", stat(a, "stars") == 3 and stat(a, "raters") == 1)
	command(b, "RateBunker", a.UserId, 99)
	check("and has a limit", stat(a, "stars") == 3)

	ShowcaseService.refresh()
	local showcase = ReplicatedStorage:FindFirstChild("Showcase") :: Instance
	check("the best loved bunker stands in the hub", showcase:GetAttribute("Plot_1") == plotA)
	command(a, "SetAccess", "showcase", false)
	ShowcaseService.refresh()
	check("unless its owner says no", showcase:GetAttribute("Plot_1") ~= plotA)
	command(a, "SetAccess", "showcase", true)
end

local function testTrade(a: Player, b: Player)
	WalletService.grant(a, { cash = 0, materials = { Wood = 10 } })
	WalletService.grant(b, { cash = 0, materials = { Scrap = 6 } })
	local wood, scrap = total(a, b, "Wood"), total(a, b, "Scrap")
	local woodA, scrapA = WalletService.count(a, "Wood"), WalletService.count(a, "Scrap")
	local hub = CFrame.new(0, 5, 40);
	(a.Character :: Model):PivotTo(hub);
	(b.Character :: Model):PivotTo(hub * CFrame.new(6, 0, 0))
	task.wait(1)

	command(a, "SetTradeOffer", "Wood", 5)
	command(a, "AcceptTrade", 1)
	check("nothing happens without a trade", WalletService.count(a, "Wood") == woodA)
	command(a, "RequestTrade", b.UserId)
	local request = received(b, "SocialRequest")
	check("b is asked", request ~= nil and request.kind == "Trade")
	command(a, "AnswerRequest", request.id, true)
	check("a cannot answer for b", received(a, "TradeState") == nil)
	command(b, "AnswerRequest", request.id, true)
	check("the trade opens for both", received(a, "TradeState") and received(b, "TradeState"))

	command(a, "SetTradeOffer", "Wood", 200)
	local state = received(b, "TradeState")
	check("nobody offers more than they have", state.theirs.Wood == woodA, state.theirs.Wood)
	command(a, "SetTradeOffer", "Wood", 5)
	command(b, "SetTradeOffer", "Scrap", 4)
	state = received(b, "TradeState")
	command(b, "AcceptTrade", state.version)
	task.wait(3.5)
	command(b, "AcceptTrade", state.version)
	check("b agrees", received(a, "TradeState").theyAgreed == true)
	command(a, "SetTradeOffer", "Wood", 1)
	command(a, "AcceptTrade", state.version)
	state = received(a, "TradeState")
	check("changing an offer takes both back", not state.theyAgreed and not state.iAgreed)
	check("nothing moved yet", WalletService.count(a, "Wood") == woodA)
	command(a, "SetTradeOffer", "Wood", 5)
	task.wait(3.5)
	state = received(a, "TradeState")
	command(a, "AcceptTrade", state.version)
	command(b, "AcceptTrade", state.version)
	command(b, "AcceptTrade", state.version)
	check(
		"both agree and it happens",
		WalletService.count(a, "Wood") == woodA - 5
			and WalletService.count(a, "Scrap") == scrapA + 4
	)
	check("nothing is lost or made", total(a, b, "Wood") == wood and total(a, b, "Scrap") == scrap)
	check("it is counted for both", stat(a, "tradesDone") == 1 and stat(b, "tradesDone") == 1)
	check("and over", received(a, "TradeState") == nil)
	command(a, "RequestTrade", b.UserId)
	check("nobody is asked again at once", received(b, "SocialRequest").id == request.id)
end

local function testQuests(a: Player)
	local quests = dataOf(a).quests
	check(
		"quests are handed out",
		#quests.daily == QuestCatalog.dailyCount and #quests.weekly == QuestCatalog.weeklyCount
	)
	local swapped = quests.daily[1].id
	command(a, "SwapQuest", 1)
	check("one can be swapped", quests.daily[1].id ~= swapped, quests.daily[1].id)
	local second = quests.daily[2].id
	command(a, "SwapQuest", 2)
	check("one a day", quests.daily[2].id == second)

	local entry = quests.daily[3]
	local quest = QuestRules.get(entry.id) :: QuestCatalog.Quest
	local done = stat(a, "questsDone")
	ProgressService.record(a, quest.stat, quest.goal)
	check("a quest is finished", entry.done == true, quest.id)
	local after = stat(a, "questsDone")
	check("and counted", after > done)
	local cash = dataOf(a).cash
	ProgressService.record(a, quest.stat, quest.goal)
	check("it does not finish twice", entry.done and stat(a, "questsDone") <= after + 2)
	check("quests reach the client", a:GetAttribute("Quest_D3") ~= nil and dataOf(a).cash >= cash)

	ServerStorage:SetAttribute("MockPurchases", true)
	task.wait(1.5)
	check("more quests can be bought", Marketplace.mockReceipt(a.UserId, "ExtraQuests", "q1"))
	check("three of them", #quests.extra == 3, #quests.extra)
	check("not twice for one receipt", Marketplace.mockReceipt(a.UserId, "ExtraQuests", "q1"))
	check("still three", #quests.extra == 3, #quests.extra)
end

local function testBlueprints(a: Player, b: Player, plotA: number)
	for _, player in { a, b } do
		Marketplace.mockSetPass(player.UserId, "BunkerArchitect", player == a)
		EntitlementService.refresh(player)
	end
	goToCell(a, plotA, 7, 1, 7)
	task.wait(1)
	command(a, "SaveBlueprint", 1)
	check("a saves a blueprint", dataOf(a).blueprints[1] ~= nil)
	command(a, "ShareBlueprint", 1, b.UserId)
	check("b, without the pass, cannot get it", #dataOf(b).blueprints == 0)
	Marketplace.mockSetPass(b.UserId, "BunkerArchitect", true)
	EntitlementService.refresh(b)
	-- The wait between two questions to the same player.
	task.wait(SocialConfig.askAgainSeconds)
	command(a, "ShareBlueprint", 1, b.UserId)
	local request = received(b, "SocialRequest")
	check("b is offered it", request ~= nil and request.kind == "Blueprint")
	command(b, "AnswerRequest", request.id, true)
	check("and has a copy", dataOf(b).blueprints[1] == dataOf(a).blueprints[1])
end

local function testDrill(a: Player, plotA: number)
	WalletService.grant(a, { cash = 500, materials = { Scrap = 10, Metal = 5 } })
	goToCell(a, plotA, 7, 1, 7)
	task.wait(1)
	command(a, "PlaceStructure", "BlastDoor", plotA, 7, 1, 6, 0)
	check("a has a door", count(plotA, "BlastDoor") == 1)
	check(
		"standing behind it is noticed",
		waitFor(5, function()
			return stat(a, "roomsSealed") == 1
		end)
	)
	command(a, "StartDrill")
	check("a drill starts outside", a:GetAttribute("DrillPhase") == nil);
	(a.Character :: Model):PivotTo(CFrame.new(0, 5, 40))
	task.wait(1)
	command(a, "StartDrill")
	check("the drill warns", a:GetAttribute("DrillPhase") == "Warning")
	goToCell(a, plotA, 7, 1, 7)
	check(
		"getting behind the door is enough",
		waitFor(4, function()
			return a:GetAttribute("DrillPhase") == "Hold"
		end)
	)
	check(
		"and staying there passes",
		waitFor(ContestCatalog.drillHoldSeconds + 4, function()
			return stat(a, "drillsPassed") == 1
		end)
	)
	local cash = dataOf(a).cash
	command(a, "SetHardMode", true)
	check("nothing pays for choosing hard mode", dataOf(a).cash == cash)
end

local function testRescue(a: Player, b: Player, c: Player, plotA: number)
	for _, player in { a, b, c } do
		dataOf(player).stats.secondsPlayed = 5000
		-- The cold bites sooner in a better bunker.
		dataOf(player).bunkers[1].tier = 3
	end
	command(a, "SetHardMode", true)
	check("a chooses hard mode", a:GetAttribute("HardMode") == true)
	command(c, "SetHardMode", false)
	local state = ReplicatedStorage:WaitForChild("Disaster")
	check(
		"a disaster starts",
		waitFor(10, function()
			return DisasterService.request("Blizzard", {
				preparation = 4,
				active = 70,
				recovery = 6,
			})
		end)
	)
	local lawn = PlotSpace.origin(plotA) * CFrame.new(20, 4, 20)
	goToCell(b, plotA, 7, 1, 7)
	goToCell(a, plotA, 6, 1, 7);
	(c.Character :: Model):PivotTo(lawn)
	waitFor(8, function()
		return state:GetAttribute("Phase") == "Active"
	end)
	command(b, "VisitBunker", plotA)
	command(a, "RequestTrade", b.UserId)
	check("nobody trades in a disaster", received(a, "TradeState") == nil)
	-- A helper close by, who does not freeze meanwhile.
	local humanoid = (c.Character :: any).Humanoid
	goToCell(b, plotA, 7, 1, 7);
	(c.Character :: Model):PivotTo(PlotSpace.origin(plotA) * CFrame.new(6, 4, 0))
	local wentDown = waitFor(55, function()
		if not RescueService.isDown(c) and Harness.position(c) then
			-- Weak, but not healed again, or the cold never wins.
			humanoid.Health = math.min(humanoid.Health, 3)
		end
		return RescueService.isDown(c)
	end)
	check(
		"c goes down instead of out",
		wentDown,
		`{c:GetAttribute("DisasterStatus")}, {c:GetAttribute("Shelter")}, warmth {c:GetAttribute(
			"Warmth"
		)}`
	)
	check(
		"and is told so",
		waitFor(2, function()
			return Harness.look(c).screens.Down == true
		end)
	)
	local cash = dataOf(b).cash
	RescueService.help(b, c)
	check("b helps them up", not RescueService.isDown(c) and Harness.position(c) ~= nil)
	check("and is rewarded", stat(b, "rescues") == 1 and dataOf(b).cash > cash)
	RescueService.help(b, c)
	check("once", stat(b, "rescues") == 1)
	goToCell(c, plotA, 8, 1, 7)
	check(
		"it ends",
		waitFor(75, function()
			return state:GetAttribute("Phase") == "Recovery"
		end)
	)
	task.wait(0.5)
	local result = received(b, "DisasterResult")
	check("b sheltered with a", table.find(result.companions, a.DisplayName) ~= nil)
	check("which counts", stat(b, "coopSurvivals") == 1 and stat(a, "coopSurvivals") == 1)
	check("it was their first", result.firstTime == true and stat(b, "seen_Blizzard") == 1)
	check("hard mode was a's alone", received(a, "DisasterResult").hard and not result.hard)
	check("and counts", stat(a, "hardSurvived") == 1 and stat(b, "hardSurvived") == 0)
	check("the disaster is in the statistics", logged(b, "DisasterEnded") == 1)
end

local function testContest(a: Player, b: Player, c: Player)
	command(a, "JoinContest")
	check("there is nothing to join", a:GetAttribute("ContestScore") == nil)
	local contest = ContestCatalog.contests[1]
	local state = ReplicatedStorage:WaitForChild("Contest")
	check(
		"the disaster is over",
		waitFor(15, function()
			return ReplicatedStorage:WaitForChild("Disaster"):GetAttribute("Phase") == "Calm"
		end)
	)
	command(a, "StartContest", contest.id)
	command(b, "StartContest", contest.id)
	check("one contest at a time", b:GetAttribute("ContestScore") == nil)
	command(b, "JoinContest")
	check("others can join", b:GetAttribute("ContestScore") == 0)
	check("and nobody is entered unasked", c:GetAttribute("ContestScore") == nil)
	ProgressService.record(a, contest.stat, 5)
	check("nothing counts before it starts", a:GetAttribute("ContestScore") == 0)
	waitFor(ContestCatalog.joinSeconds + 3, function()
		return state:GetAttribute("Phase") == "Running"
	end)
	command(c, "JoinContest")
	check("nobody joins late", c:GetAttribute("ContestScore") == nil)
	ProgressService.record(a, contest.stat, contest.least + 5)
	ProgressService.record(b, contest.stat, contest.least)
	ProgressService.record(c, contest.stat, 50)
	check("scores count", a:GetAttribute("ContestScore") == contest.least + 5)
	return function()
		check(
			"the contest ends",
			waitFor(contest.seconds + 5, function()
				return state:GetAttribute("Phase") == "Resting"
			end)
		)
		check("a wins", stat(a, "contestsWon") == 1 and stat(b, "contestsWon") == 0)
		check(
			"both finished, c did not play",
			stat(b, "contestsFinished") == 1 and stat(c, "contestsFinished") == 0
		)
		local result = received(b, "ContestResult")
		check("b is second of two", result.rank == 2 and #result.places == 2)
		check("the best score is kept", stat(a, `best_{contest.id}`) == contest.least + 5)
		command(a, "StartContest", contest.id)
		check("the next one has to wait", a:GetAttribute("ContestScore") == nil)
	end
end

local function testBoards(a: Player, b: Player)
	dataOf(b).stats.stars = nil
	LeaderboardService.write(a)
	local memory = BoardBackend.memory :: any
	check("scores are written", memory.Stars[a.UserId] == 3)
	check("nothing is written for none", memory.Stars[b.UserId] == nil)
	memory.Stars[-900] = 50
	command(b, "RequestBoard", "Stars", false)
	local board: any = nil
	waitFor(10, function()
		board = received(b, "Board")
		return board ~= nil
	end)
	check("the board of all servers arrives", board ~= nil and #board == 2, board and #board)
	check("in order", board[1].score == 50 and board[2].userId == a.UserId)
	a:SetAttribute("SaveState", "Unsaved")
	memory.Stars[a.UserId] = nil
	LeaderboardService.write(a)
	check("a visit without its save writes nothing", memory.Stars[a.UserId] == nil)
	a:SetAttribute("SaveState", nil)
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
	local plotA = PlotService.getPlotId(a) :: number
	-- Roblox's own answer depends on the account. The Release test covers a no.
	EligibilityService.pretend(function(): any
		return { IsPaidItemTradingAllowed = true }
	end)
	for _, player in { a, b, c } do
		EligibilityService.refresh(player)
	end
	testTutorial(c)
	for _, player in { a, b } do
		ProgressService.addXp(player, 3000)
		dataOf(player).bunkers[1].tier = 3
		WalletService.grant(player, { cash = 500, materials = {} })
	end
	command(c, "RequestTrade", b.UserId)
	check("trading needs a level", received(b, "SocialRequest") == nil)
	testVisits(a, b, plotA)
	testTrade(a, b)
	testQuests(a)
	testBlueprints(a, b, plotA)
	testDrill(a, plotA)
	testRescue(a, b, c, plotA)
	local finishContest = testContest(a, b, c)
	testBoards(a, b)

	command(c, "SetSetting", "ShareStatistics", false)
	local before = #Telemetry.log
	command(c, "SkipTutorial")
	check("who says no is not counted", #Telemetry.log == before)
	finishContest()

	for _, player in { a, b, c } do
		local seen = Harness.look(player)
		check(`{player.Name} has no errors`, #seen.errors == 0, table.concat(seen.errors, "; "))
		for _, name in SCREENS do
			check(`{player.Name} has the {name} screen`, seen.screens[name] ~= nil)
		end
	end

	-- What lasts
	local stars, quests = stat(a, "stars"), dataOf(a).quests.daily[3].id
	local swapDay = dataOf(a).quests.swapDay
	local key = SaveBackend.keyFor(a.UserId)
	local memory = assert(SaveBackend.memory) :: MemoryStore.MemoryStore
	command(a, "SetAccess", "visits", "Friends")
	Harness.leave(a)
	waitFor(15, function()
		return (memory.read(key) :: any).lock == nil
	end)
	for candidate = -12, -1 do
		local other = SaveBackend.keyFor(candidate)
		if not memory.read(other) then
			memory.write(other, memory.read(key) :: any)
		end
	end
	StudioTestService:AddPlayers(1)
	local back: Player? = nil
	check(
		"a comes back",
		waitFor(60, function()
			for _, player in Players:GetPlayers() do
				if player ~= b and player ~= c and SessionService.isReady(player) then
					back = player
				end
			end
			return back ~= nil
		end)
	)
	local again = assert(back)
	check("with the stars", stat(again, "stars") == stars)
	check("the same quests, already done", dataOf(again).quests.daily[3].id == quests)
	check("which stay done", dataOf(again).quests.daily[3].done == true)
	check("the swap used", dataOf(again).quests.swapDay == swapDay)
	check("and the bunker's rules", dataOf(again).access.visits == "Friends")
	check("published", again:GetAttribute("Access_visits") == "Friends")
end

Harness.run("Phase8", run)
