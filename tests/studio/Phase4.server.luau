--!strict
-- Runs all five disasters, shortened, with real clients. Only in the place built from
-- test.project.json. Start it from the Studio command bar:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "Phase4"))
-- It takes about five minutes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Server = ServerScriptService.Server
local DisasterService = require(Server.Services.DisasterService)
local PlotService = require(Server.Services.PlotService)
local ProgressService = require(Server.Services.ProgressService)
local RubbleService = require(Server.Services.RubbleService)
local SessionService = require(Server.Services.SessionService)
local WalletService = require(Server.Services.WalletService)
local Harness = require(script.Parent.Harness)

local check = Harness.check
local waitFor = Harness.waitFor
local command = Harness.command

local PREPARATION, RECOVERY = 4, 6

local state: Instance

local function dataOf(player: Player): any
	return SessionService.getData(player)
end

local function stat(player: Player, name: string): number
	return dataOf(player).stats[name] or 0
end

local function humanoidOf(player: Player): Humanoid
	return (player.Character :: any).Humanoid
end

local function goTo(player: Player, position: Vector3)
	(player.Character :: Model):PivotTo(CFrame.new(position))
end

local function goToCell(player: Player, plotId: number, x: number, y: number, z: number)
	(player.Character :: Model):PivotTo(PlotSpace.cellFrame(plotId, x, y, z))
end

-- On the lawn in front of the player's own plot number, away from the others.
local function surfaceOf(plotId: number): Vector3
	return PlotSpace.origin(plotId).Position + Vector3.new(40, 4, 40)
end

local function phaseIs(phase: string): () -> boolean
	return function(): boolean
		return state:GetAttribute("Phase") == phase
	end
end

local function begin(id: string, active: number)
	check(
		`{id}: starts on request`,
		waitFor(10, function()
			return DisasterService.request(id, {
				preparation = PREPARATION,
				active = active,
				recovery = RECOVERY,
			})
		end)
	)
	check(`{id}: warns`, waitFor(5, phaseIs("Preparation")))
	check(`{id}: says which`, state:GetAttribute("DisasterId") == id)
end

local function wornCount(plotId: number): (number, number)
	local worn, broken = 0, 0
	for _, model in (PlotService.getContents(plotId) :: any).Structures:GetChildren() do
		-- Machines also wear a little by running, which is not what is counted here.
		worn += if (model:GetAttribute("Condition") or 1) < 0.97 then 1 else 0
		broken += if model:GetAttribute("Broken") then 1 else 0
	end
	return worn, broken
end

local function standing(player: Player): boolean
	return Harness.position(player) ~= nil
end

local function run()
	local a, b, c = table.unpack(Harness.waitForPlayers(3))
	check(
		"everyone is ready",
		waitFor(60, function()
			return SessionService.isReady(a)
				and SessionService.isReady(b)
				and SessionService.isReady(c)
				and standing(a)
				and standing(b)
				and standing(c)
		end)
	)
	state = ReplicatedStorage:WaitForChild("Disaster")
	check(
		"the server is calm and counts down",
		waitFor(5, function()
			return state:GetAttribute("Phase") == "Calm" and state:GetAttribute("EndsAt") ~= nil
		end)
	)

	-- a and b have been here before. c is new, so nothing may hurt c.
	for _, player in { a, b } do
		dataOf(player).stats.secondsPlayed = 5000
		dataOf(player).bunkers[1].tier = 3
	end
	local plotA = PlotService.getPlotId(a) :: number
	local plotB = PlotService.getPlotId(b) :: number
	local plotC = PlotService.getPlotId(c) :: number
	for _, entry in
		{
			{ plotB, b, "HandCrankGenerator", 6, 1, 6, 0 },
			{ plotB, b, "WaterPurifier", 6, 1, 8, 0 },
			{ plotC, c, "HandCrankGenerator", 6, 1, 6, 0 },
		} :: { any }
	do
		local placed, reason = PlotService.placeStructure(
			entry[2],
			entry[1],
			entry[3],
			entry[4],
			entry[5],
			entry[6],
			entry[7]
		)
		check(`{entry[3]} is placed`, placed, reason)
	end
	local before = PlotService.countStructures(plotB)

	-- Thunderstorm: a and c outside, b inside.
	begin("Thunderstorm", 22)
	goTo(a, surfaceOf(plotA))
	goTo(c, surfaceOf(plotC))
	goToCell(b, plotB, 7, 1, 7)
	check(
		"b is told they are underground",
		waitFor(3, function()
			return b:GetAttribute("Shelter") == "Exposed" and a:GetAttribute("Shelter") == "Surface"
		end)
	)
	check("c is told they are protected", c:GetAttribute("DisasterStatus") == "Protected")
	check("nobody is hurt during the warning", humanoidOf(a).Health == 100)
	local cashA, cashB, cashC = dataOf(a).cash, dataOf(b).cash, dataOf(c).cash
	check("the storm begins", waitFor(8, phaseIs("Active")))
	local lowest = 100
	local safe = true
	local endOfStorm = os.clock() + 21
	while os.clock() < endOfStorm do
		if standing(a) then
			lowest = math.min(lowest, humanoidOf(a).Health)
		else
			lowest = 0
		end
		safe = safe and humanoidOf(b).Health == 100
		task.wait(0.25)
	end
	check("lightning hurts a, who stands still outside", lowest < 100, lowest)
	check("and never b, underground", safe)
	check("nor c", standing(c) and humanoidOf(c).Health == 100)
	check("it ends", waitFor(8, phaseIs("Recovery")))
	task.wait(0.5)
	check("the surge hurts b's machines", (wornCount(plotB)) > 0, (wornCount(plotB)))
	check("and none of c's", (wornCount(plotC)) == 0)
	check("b is paid", dataOf(b).cash > cashB, dataOf(b).cash - cashB)
	check("a is paid something", dataOf(a).cash > cashA, dataOf(a).cash - cashA)
	check("c, who sat it out unhurt, is not", dataOf(c).cash == cashC)
	check("b's survival is counted", stat(b, "survived_Thunderstorm") == 1)
	check("and earns an achievement", b:GetAttribute("Achievement_Survivor1") == true)
	check("the server is calm again", waitFor(RECOVERY + 4, phaseIs("Calm")))
	check("nothing is left on b", b:GetAttribute("Shelter") == nil)

	-- Flood: b sinks in the bottom of the bunker, c watches from below.
	waitFor(10, function()
		return standing(a)
	end)
	humanoidOf(b).Health = 100
	begin("FlashFlood", 65)
	goTo(a, surfaceOf(plotA))
	goToCell(b, plotB, 7, 1, 7)
	goToCell(c, plotC, 7, 1, 7)
	waitFor(8, phaseIs("Active"))
	local contentsB = PlotService.getContents(plotB) :: Folder
	check(
		"water comes in",
		waitFor(5, function()
			return contentsB:GetAttribute("WaterY") ~= nil
		end)
	)
	local early = contentsB:GetAttribute("WaterY") :: number
	task.wait(8)
	local later = contentsB:GetAttribute("WaterY") :: number
	check("and rises", later > early, later - early)
	check("a, on the lawn, is hurt", not standing(a) or humanoidOf(a).Health < 95)
	check(
		"c has a dry bunker",
		(PlotService.getContents(plotC) :: Folder):GetAttribute("WaterY") == nil
	)
	check(
		"b drowns when it closes over them",
		waitFor(56, function()
			return not standing(b) or humanoidOf(b).Health < 95
		end)
	)
	check("it ends", waitFor(65, phaseIs("Recovery")))
	check("the server is calm again", waitFor(RECOVERY + 4, phaseIs("Calm")))
	check("the water is gone", contentsB:GetAttribute("WaterY") == nil)

	-- Earthquake
	waitFor(12, function()
		return standing(a) and standing(b)
	end)
	begin("Earthquake", 24)
	humanoidOf(b).MaxHealth = 100000
	humanoidOf(b).Health = 100000
	-- The dig site behind the starter room has bare rock overhead on both sides of the sign.
	goToCell(b, plotB, 6, 1, 10)
	waitFor(8, phaseIs("Active"))
	check(
		"rock falls beside b",
		waitFor(22, function()
			return RubbleService.count(plotB) > 0
		end)
	)
	check("it ends", waitFor(30, phaseIs("Recovery")))
	local worn = (wornCount(plotB))
	check("structures are damaged", worn > 0, worn)
	check("and all still stand", PlotService.countStructures(plotB) == before)
	local rubble = contentsB:FindFirstChild("Rubble") :: Model
	if rubble then
		goTo(b, rubble:GetPivot().Position + Vector3.new(0, 4, 0))
		task.wait(1)
		local stone = dataOf(b).backpack.Stone or 0
		local count = RubbleService.count(plotB)
		command(b, "ClearRubble", plotB, rubble:GetAttribute("RubbleId"))
		check("rubble can be cleared", RubbleService.count(plotB) == count - 1)
		check("and gives stone", (dataOf(b).backpack.Stone or 0) == stone + 1)
	end
	check("the server is calm again", waitFor(RECOVERY + 6, phaseIs("Calm")))

	-- Blizzard: a freezes outside, b keeps warmer underground.
	waitFor(12, function()
		return standing(a)
	end)
	begin("Blizzard", 45)
	humanoidOf(a).Health = 100
	goTo(a, surfaceOf(plotA))
	goToCell(b, plotB, 7, 1, 7)
	waitFor(8, phaseIs("Active"))
	task.wait(10)
	local warmA = a:GetAttribute("Warmth") :: number? or 0
	local warmB = b:GetAttribute("Warmth") :: number? or 0
	check("a cools faster than b", warmA < warmB and warmB < 100, `{warmA} and {warmB}`)
	check("c feels nothing", c:GetAttribute("Warmth") == nil)
	check(
		"a freezes and is knocked out",
		waitFor(34, function()
			return a:GetAttribute("DisasterStatus") == "Out"
		end)
	)
	check(
		"a comes back",
		waitFor(12, function()
			return standing(a)
		end)
	)
	local cashOut = dataOf(a).cash
	local survivedA = stat(a, "survived_Blizzard")
	check("it ends", waitFor(45, phaseIs("Recovery")))
	task.wait(0.5)
	check("a was not hurt again", standing(a) and humanoidOf(a).Health == 100)
	check("a still gets a share", dataOf(a).cash > cashOut, dataOf(a).cash - cashOut)
	check("but did not survive it", stat(a, "survived_Blizzard") == survivedA)
	check("b did", stat(b, "survived_Blizzard") == 1)
	check("the server is calm again", waitFor(RECOVERY + 6, phaseIs("Calm")))

	-- Meteors
	begin("MeteorShower", 25)
	goToCell(a, plotA, 7, 1, 7)
	waitFor(8, phaseIs("Active"))
	local loot = Workspace:WaitForChild("Loot")
	check(
		"meteors leave pieces",
		waitFor(24, function()
			return #loot:GetChildren() > 0
		end)
	)
	local piece = loot:FindFirstChildWhichIsA("Model") :: Model
	local crystals = dataOf(c).backpack.GlowCrystal or 0
	goTo(c, piece:GetPivot().Position + Vector3.new(0, 3, 0))
	task.wait(1)
	check(
		"which nobody can take during the shower",
		(dataOf(c).backpack.GlowCrystal or 0) == crystals
	)
	check("it ends", waitFor(30, phaseIs("Recovery")))
	piece = loot:FindFirstChildWhichIsA("Model") :: Model
	goTo(c, piece:GetPivot().Position + Vector3.new(0, 3, 0))
	check(
		"and anyone can afterwards",
		waitFor(5, function()
			return (dataOf(c).backpack.GlowCrystal or 0) > crystals
		end)
	)
	check("the server is calm again", waitFor(RECOVERY + 6, phaseIs("Calm")))
	check("the rest disappears", #loot:GetChildren() == 0)

	-- Repairs
	check("all of b's bunker still stands", PlotService.countStructures(plotB) == before)
	SessionService.save(b)
	check("damage is saved", #dataOf(b).bunkers[1].wear > 0, dataOf(b).bunkers[1].wear)
	WalletService.grant(b, { cash = 1000, materials = { Scrap = 8 } })
	local tank: Model? = nil
	for _, model in (contentsB :: any).Structures:GetChildren() do
		if model:GetAttribute("StructureId") == "WaterPurifier" then
			tank = model
		end
	end
	local tankId = (tank :: Model):GetAttribute("PlacementId") :: number
	PlotService.damageStructure(plotB, tankId, 9999)
	check("a ruined structure stands but is broken", (tank :: Model):GetAttribute("Broken") == true)
	local price, count = PlotService.getRepairPrice(plotB)
	local cash = dataOf(b).cash
	command(b, "RepairAll")
	check("everything is repaired", (wornCount(plotB)) == 0, `{count} for ${price}`)
	check("for the price shown", dataOf(b).cash == cash - price and price > 0)
	command(b, "RepairAll")
	check("repairing nothing is free", dataOf(b).cash == cash - price)

	ProgressService.addXp(b, 2000)
	goTo(b, Vector3.new(0, 5, -78))
	task.wait(1)
	command(b, "BuyTool", "RepairWrench")
	check("the shop sells the wrench", dataOf(b).tools.RepairWrench == 1)
end

Harness.run("Phase4", run)
