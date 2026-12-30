--!strict
-- Buys everything from the pretend shop with real clients, and tries to get it without paying. Nothing
-- here reaches Roblox's shop. Only in the place built from test.project.json. Start it from the Studio
-- command bar:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "Phase7"))
-- It takes about three minutes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StudioTestService = game:GetService("StudioTestService")
local Workspace = game:GetService("Workspace")

local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Server = ServerScriptService.Server
local MemoryStore = require(Server.Data.MemoryStore)
local SaveBackend = require(Server.Data.SaveBackend)
local DisasterState = require(Server.Disasters.DisasterState)
local Marketplace = require(Server.Monetization.Marketplace)
local BoostService = require(Server.Services.BoostService)
local EntitlementService = require(Server.Services.EntitlementService)
local PlotService = require(Server.Services.PlotService)
local SessionService = require(Server.Services.SessionService)
local WalletService = require(Server.Services.WalletService)
local Harness = require(script.Parent.Harness)

local check = Harness.check
local waitFor = Harness.waitFor
local command = Harness.command

local function dataOf(player: Player): any
	return SessionService.getData(player)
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

local function goTo(player: Player, plotId: number)
	(player.Character :: Model):PivotTo(PlotSpace.cellFrame(plotId, 7, 1, 9))
	task.wait(1)
end

local function setPass(player: Player, key: string, owned: boolean)
	Marketplace.mockSetPass(player.UserId, key, owned)
	EntitlementService.refresh(player)
	task.wait(0.3)
end

local function run()
	local a, b = table.unpack(Harness.waitForPlayers(2))
	check(
		"everyone is ready",
		waitFor(60, function()
			return SessionService.isReady(a)
				and SessionService.isReady(b)
				and a.Character ~= nil
				and b.Character ~= nil
		end)
	)
	local memory =
		assert(SaveBackend.memory, "the stand-in store is not in use") :: MemoryStore.MemoryStore
	local keyA = SaveBackend.keyFor(a.UserId)
	local function stored(): any
		return (memory.read(keyA) :: any).data
	end

	-- Without the pretend shop
	command(a, "MockPurchase", "CashSmall")
	command(a, "MockPurchase", "Vip")
	check("the pretend shop is closed by default", dataOf(a).cash == 50, dataOf(a).cash)
	check("and gives no pass", a:GetAttribute("Pass_Vip") == nil)
	check("nor does the test's own door", not Marketplace.mockReceipt(a.UserId, "CashSmall"))

	ServerStorage:SetAttribute("MockPurchases", true)
	task.wait(1.5)
	WalletService.grant(a, { cash = 3000, materials = {} })
	local plot = PlotService.getPlotId(a) :: number
	goTo(a, plot)

	-- Without paying
	command(a, "PlaceStructure", "RetroStool", plot, 7, 1, 8, 0)
	check("collections need their pass", count(plot, "RetroStool") == 0)
	command(a, "SetLook", "Robot", true)
	check(
		"so do looks",
		a:GetAttribute("Look_Companion") == nil and dataOf(a).looks.Companion == nil
	)
	command(a, "OpenBunker", 2)
	check("and a second bunker", #dataOf(a).bunkers == 1)
	command(a, "SaveBlueprint", 1)
	check("and blueprints", #dataOf(a).blueprints == 0)
	command(a, "UseRepairKit")
	check("a repair kit cannot go below none", dataOf(a).repairKits == 0)
	command(a, "MockPurchase", "Nope")
	command(a, "MockPurchase", 5)
	command(a, "MockPurchase")
	command(a, "MockPurchase", "ExtraQuests")
	check("unknown and unfinished offers give nothing", #dataOf(a).purchaseIds == 0)
	check("not even with a receipt", not Marketplace.mockReceipt(a.UserId, "ExtraQuests", "q"))
	check("which is not marked as done", #dataOf(a).purchaseIds == 0)

	-- Receipts
	local small = 250
	local before = dataOf(a).cash
	command(a, "MockPurchase", "CashSmall")
	check(
		"cash arrives",
		waitFor(5, function()
			return dataOf(a).cash == before + small
		end),
		dataOf(a).cash - before
	)
	check(
		"and is saved with its receipt",
		stored().cash == before + small and #stored().purchaseIds == 1
	)
	check("only for the buyer", dataOf(b).cash == 50 and #dataOf(b).purchaseIds == 0)

	before = dataOf(a).cash
	check("a receipt is confirmed", Marketplace.mockReceipt(a.UserId, "CashSmall", "same"))
	check("and again when repeated", Marketplace.mockReceipt(a.UserId, "CashSmall", "same"))
	check("but pays once", dataOf(a).cash == before + small, dataOf(a).cash - before)
	local done = 0
	for _ = 1, 5 do
		task.spawn(function()
			if Marketplace.mockReceipt(a.UserId, "CashSmall", "together") then
				done += 1
			end
		end)
	end
	waitFor(10, function()
		return done == 5
	end)
	check("five at the same moment are all confirmed", done == 5, done)
	check("and pay once", dataOf(a).cash == before + 2 * small, dataOf(a).cash - before)

	before = dataOf(a).cash
	memory.failNext(1000, false, { SaveBackend.keyFor(b.UserId) })
	check(
		"a receipt waits when saving fails",
		not Marketplace.mockReceipt(a.UserId, "CashSmall", "late")
	)
	check("the player can already use it", dataOf(a).cash == before + small)
	memory.failNext(0)
	check("it is confirmed later", Marketplace.mockRedeliver(a.UserId) == 1)
	check(
		"without paying twice",
		dataOf(a).cash == before + small and stored().cash == before + small
	)
	check(
		"nobody absent is confirmed",
		not Marketplace.mockReceipt(987654321, "CashSmall", "absent")
	)

	-- Supplies
	local wood = WalletService.count(a, "Wood")
	Marketplace.mockReceipt(a.UserId, "EmergencySupplies")
	check("supplies arrive", WalletService.count(a, "Wood") == wood + 8)
	Marketplace.mockReceipt(a.UserId, "RepairKit")
	check("a repair kit arrives", a:GetAttribute("RepairKits") == 1)
	command(a, "UseRepairKit")
	check("and is kept while nothing is damaged", dataOf(a).repairKits == 1)
	PlotService.damageStructure(plot, idOf(plot, "BunkBed"), 5)
	local _, damaged = PlotService.getRepairPrice(plot)
	check("something is damaged", damaged > 0, damaged)
	before = dataOf(a).cash
	command(a, "UseRepairKit")
	_, damaged = PlotService.getRepairPrice(plot)
	check("the kit mends it for no cash", damaged == 0 and dataOf(a).cash == before)
	check("and is used up", dataOf(a).repairKits == 0)

	-- Boosts
	check("digging has its usual speed", BoostService.digSpeed(a) == 1)
	Marketplace.mockReceipt(a.UserId, "DigBoost")
	check("the digging boost works", BoostService.digSpeed(a) == MonetizationConfig.digSpeed)
	check("only for its owner", BoostService.digSpeed(b) == 1)
	local left = dataOf(a).boosts.Dig
	task.wait(3)
	check("and runs down", dataOf(a).boosts.Dig < left - 1, dataOf(a).boosts.Dig)
	Marketplace.mockReceipt(a.UserId, "ResourceBoost")
	local dirt = WalletService.count(a, "Dirt")
	for _ = 1, 8 do
		BoostService.collect(a, "Dirt")
	end
	local got = WalletService.count(a, "Dirt") - dirt
	check("every fourth piece counts twice", got == 10, got)
	Marketplace.mockReceipt(a.UserId, "ServerBoost")
	check("a server boost is announced", ReplicatedStorage:GetAttribute("ServerBoostEndsAt") ~= nil)
	dirt = WalletService.count(b, "Dirt")
	for _ = 1, 4 do
		BoostService.collect(b, "Dirt")
	end
	got = WalletService.count(b, "Dirt") - dirt
	check("and helps everyone", got == 5, got)
	Marketplace.mockReceipt(b.UserId, "ServerBoost")
	local waiting = dataOf(b).boosts.Server
	task.wait(3)
	check("a second one waits its turn", dataOf(b).boosts.Server == waiting, waiting)

	-- Passes
	command(a, "MockPurchase", "Vip")
	check(
		"a pass is found by asking the shop",
		waitFor(5, function()
			return a:GetAttribute("Pass_Vip") == true
		end)
	)
	check(
		"a pass is not written into the save",
		not string.find(game:GetService("HttpService"):JSONEncode(dataOf(a)), "Vip")
	)
	command(a, "PlaceStructure", "RetroStool", plot, 7, 1, 8, 0)
	check("its collection can be built", count(plot, "RetroStool") == 1)
	check("its name tag shows", a:GetAttribute("Look_NameTag") == "VipTag")
	command(a, "SetLook", "VipTag", false)
	check("and can be hidden", a:GetAttribute("Look_NameTag") == nil)
	command(a, "SetLook", "VipTag", true)
	setPass(a, "GoldenTools", true)
	check("the golden skin is on", a:GetAttribute("Look_ToolSkin") == "GoldenTools")
	setPass(a, "RobotAssistant", true)
	check("the robot comes along", a:GetAttribute("Look_Companion") == "Robot")

	command(a, "PaintStructure", plot, idOf(plot, "RetroStool"), 11)
	local function paint(): number
		for _, placement in PlotService.getPlacements(plot) do
			if placement.structureId == "RetroStool" then
				return placement.paint
			end
		end
		return -1
	end
	check("extra colors need their pass", paint() ~= 11, paint())
	setPass(a, "AdvancedBuilder", true)
	command(a, "PaintStructure", plot, idOf(plot, "RetroStool"), 11)
	check("and work with it", paint() == 11, paint())

	-- Blueprints
	setPass(a, "BunkerArchitect", true)
	goTo(a, plot)
	command(a, "SaveBlueprint", 1)
	check("a room is saved", (a:GetAttribute("Blueprint_1") or 0) :: number > 0)
	command(a, "SaveBlueprint", 4)
	check("only as many as the pass gives", #dataOf(a).blueprints == 1)
	command(a, "SellStructure", plot, idOf(plot, "RetroStool"))
	check("the stool is gone", count(plot, "RetroStool") == 0)
	before = dataOf(a).cash
	command(a, "BuildBlueprint", 1)
	check("the blueprint brings it back", count(plot, "RetroStool") == 1 and paint() == 11)
	check("for what it costs", dataOf(a).cash < before, before - dataOf(a).cash)
	command(a, "UndoBuild")
	check("one undo takes it away", count(plot, "RetroStool") == 0 and dataOf(a).cash == before)
	command(a, "PlaceStructure", "RetroStool", plot, 7, 1, 8, 0)

	setPass(a, "Vip", false)
	check("a pass that ended is noticed", a:GetAttribute("Pass_Vip") == nil)
	check("what was built stays", count(plot, "RetroStool") == 1)
	command(a, "PlaceStructure", "RetroStool", plot, 7, 1, 7, 0)
	check("but no more can be built", count(plot, "RetroStool") == 1)

	-- The second bunker
	setPass(a, "BunkerSlot", true)
	local money, played = dataOf(a).cash, dataOf(a).stats.secondsPlayed or 0
	command(a, "OpenBunker", 3)
	check("a third bunker is refused", dataOf(a).activeBunker == 1)
	local function open(index: number): boolean
		command(a, "OpenBunker", index)
		return waitFor(20, function()
			return a:GetAttribute("ActiveBunker") == index
				and a:GetAttribute("SwitchingBunker") == nil
		end)
	end
	check("a second one opens", open(2))
	local second = PlotService.getPlotId(a) :: number
	check("it is new", second ~= nil and count(second, "RetroStool") == 0)
	check("the cash is shared", dataOf(a).cash == money, dataOf(a).cash)
	check("the first is in the save", string.find(dataOf(a).bunkers[1].layout, "RetroStool") ~= nil)
	check("the character is somewhere safe", Harness.position(a) ~= nil)
	command(a, "UndoBuild")
	check("undo does not reach the other bunker", count(second, "RetroStool") == 0)
	goTo(a, second)
	command(a, "PlaceStructure", "Stool", second, 7, 1, 8, 0)
	local stools = count(second, "Stool")
	task.wait(5)
	check("back to the first", open(1))
	plot = PlotService.getPlotId(a) :: number
	check("everything is still there", count(plot, "RetroStool") == 1)
	task.wait(5)
	check("and to the second again", open(2))
	second = PlotService.getPlotId(a) :: number
	check("which kept its stool", count(second, "Stool") == stools and stools > 0, stools)
	check("play time was not lost", dataOf(a).stats.secondsPlayed >= played)

	Workspace:SetAttribute("StartDisaster", "Blizzard")
	check(
		"a disaster is announced",
		waitFor(20, function()
			return DisasterState.phase() == "Preparation"
		end)
	)
	command(a, "OpenBunker", 1)
	check("nobody changes bunkers now", a:GetAttribute("ActiveBunker") == 2)

	for _, player in { a, b } do
		local seen = Harness.look(player)
		check(`{player.Name} has no errors`, #seen.errors == 0, table.concat(seen.errors, "; "))
	end

	-- Paying and leaving before it could be saved
	before = dataOf(a).cash
	local userA = a.UserId
	memory.failNext(1000, false, { SaveBackend.keyFor(b.UserId) })
	task.spawn(Marketplace.mockReceipt, userA, "CashLarge", "leaving")
	task.wait(0.5)
	check("the reward is there while saving fails", dataOf(a).cash == before + 2000)
	memory.failNext(0)
	Harness.leave(a)
	check(
		"leaving saves it with its receipt",
		waitFor(15, function()
			local record = memory.read(keyA) :: any
			return record.lock == nil
				and record.data.cash == before + 2000
				and table.find(record.data.purchaseIds, "leaving") ~= nil
		end)
	)
	local record = memory.read(keyA) :: any
	for candidate = -12, -1 do
		local other = SaveBackend.keyFor(candidate)
		if not memory.read(other) then
			memory.write(other, record)
		end
		Marketplace.mockSetPass(candidate, "BunkerSlot", true)
	end
	StudioTestService:AddPlayers(1)
	local back: Player? = nil
	check(
		"a comes back",
		waitFor(60, function()
			for _, player in Players:GetPlayers() do
				if player ~= b and SessionService.isReady(player) and dataOf(player) then
					back = player
				end
			end
			return back ~= nil
		end)
	)
	local again = assert(back)
	check("into the second bunker", again:GetAttribute("ActiveBunker") == 2)
	check("with the cash", dataOf(again).cash == before + 2000, dataOf(again).cash)
	check(
		"the open receipt is confirmed on the next visit",
		Marketplace.mockReceipt(again.UserId, "CashLarge", "leaving")
	)
	check("and does not pay again", dataOf(again).cash == before + 2000, dataOf(again).cash)
	check("the boost went on where it was", (dataOf(again).boosts.Dig or 0) > 60)
end

Harness.run("Phase7", run)
