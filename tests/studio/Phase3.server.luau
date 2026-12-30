--!strict
-- Earns, spends, saves and comes back with real clients. Only in the place built from
-- test.project.json. It uses the stand-in store in SaveBackend, not Roblox's. Start it from the Studio
-- command bar:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "Phase3"))

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StudioTestService = game:GetService("StudioTestService")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Server = ServerScriptService.Server
local MemoryStore = require(Server.Data.MemoryStore)
local SaveBackend = require(Server.Data.SaveBackend)
local PlotService = require(Server.Services.PlotService)
local ProgressService = require(Server.Services.ProgressService)
local SessionService = require(Server.Services.SessionService)
local WalletService = require(Server.Services.WalletService)
local Harness = require(script.Parent.Harness)

local check = Harness.check
local waitFor = Harness.waitFor
local command = Harness.command

local function dataOf(player: Player): any
	return SessionService.getData(player)
end

local function cash(player: Player): number
	return dataOf(player).cash
end

local function has(player: Player, id: string): number
	return dataOf(player).backpack[id] or 0
end

local function carriedInTotal(player: Player): number
	local total = 0
	for _, count in dataOf(player).backpack do
		total += count
	end
	return total
end

local function goToCell(player: Player, x: number, y: number, z: number)
	local plotId = PlotService.getPlotId(player) :: number
	(player.Character :: Model):PivotTo(PlotSpace.cellFrame(plotId, x, y, z))
	task.wait(1)
end

-- Stands in front of a hub station, on the side of the plaza.
local function goToStation(player: Player, stationId: string)
	for _, station in WorldConfig.stations do
		if station.id == stationId then
			local at = Vector3.new(station.x, 0, station.z)
			local front = at - at.Unit * 18
			(player.Character :: Model):PivotTo(CFrame.new(front + Vector3.new(0, 5, 0)))
			task.wait(1)
		end
	end
end

local function holding(player: Player): string?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return if tool then tool:GetAttribute("ToolId") :: string? else nil
end

local function isReady(player: Player): boolean
	return SessionService.isReady(player) and holding(player) ~= nil
end

local function structures(player: Player): { Instance }
	local contents = PlotService.getContents(PlotService.getPlotId(player)) :: any
	return contents.Structures:GetChildren()
end

-- The same text for the same data, whatever order its keys are in.
local function describe(value: any): string
	if type(value) ~= "table" then
		return tostring(value)
	end
	local list: { string } = {}
	for key, child in value do
		table.insert(list, `{key}={describe(child)}`)
	end
	table.sort(list)
	return `\{{table.concat(list, ",")}\}`
end

-- What a request could cheat with. An autosave at that moment changes other things, such as the water.
local function valuables(player: Player): string
	local data = dataOf(player)
	return describe({
		cash = data.cash,
		backpack = data.backpack,
		tools = data.tools,
		tier = data.bunkers[1].tier,
	})
end

-- The saves of the other players, whose autosaves must not use up a failure meant for `player`.
local function othersThan(player: Player?): { string }
	local keys: { string } = {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			table.insert(keys, SaveBackend.keyFor(other.UserId))
		end
	end
	return keys
end

local function run()
	local a, b, c = table.unpack(Harness.waitForPlayers(3))
	check(
		"everyone is ready with a tool in hand",
		waitFor(60, function()
			return isReady(a) and isReady(b) and isReady(c)
		end)
	)
	local memory =
		assert(SaveBackend.memory, "the stand-in store is not in use") :: MemoryStore.MemoryStore
	local plot = PlotService.getPlotId(a) :: number
	check("a new player has $50", cash(a) == 50 and a:GetAttribute("Cash") == 50, cash(a))
	check("and a rusty shovel in hand", holding(a) == "RustyShovel")
	check(
		"and a save that is locked",
		(memory.read(SaveBackend.keyFor(a.UserId)) :: any).lock ~= nil
	)

	-- Too poor, too early, wrong place.
	command(a, "UpgradeBunker")
	check("a bunker upgrade needs $100", dataOf(a).bunkers[1].tier == 1 and cash(a) == 50)
	command(a, "BuyTool", "SteelShovel")
	check("tools are not sold away from the shop", dataOf(a).tools.SteelShovel == nil)
	command(a, "SellHaul")
	command(a, "BuyMaterial", "Wood", 1)
	check("nothing to sell, nowhere to buy", cash(a) == 50 and has(a, "Wood") == 0)

	-- The first minutes, as the tutorial asks.
	goToCell(a, 7, 1, 10)
	for _, cell in { { 7, 1, 11 }, { 6, 1, 11 }, { 8, 1, 11 }, { 5, 1, 10 }, { 9, 1, 10 } } do
		for _ = 1, 6 do
			if not PlotService.isOpen(plot, cell[1], cell[2], cell[3]) then
				command(a, "Dig", plot, cell[1], cell[2], cell[3])
			end
		end
	end
	check("five cells are dug", dataOf(a).stats.cellsDug == 5, dataOf(a).stats.cellsDug)
	check("which pays $30 and 3 Wood", cash(a) == 80 and has(a, "Wood") >= 3, cash(a))
	check("and gives experience", dataOf(a).xp >= 10, dataOf(a).xp)
	check("the client sees the next step", a:GetAttribute("TutorialStep") == 2)
	for _, x in { 6, 8, 7 } do
		goToCell(a, x, 1, 11)
	end
	local worth = has(a, "Dirt")
	local wood = has(a, "Wood")
	goToCell(a, 7, 1, 8)
	command(a, "SellHaul")
	check("the haul is sold", has(a, "Dirt") == 0 and worth > 0, worth)
	check("at 80% with the reward on top", cash(a) >= 80 + 20 + math.floor(worth * 0.8), cash(a))
	check("resources are kept", has(a, "Wood") == wood)
	local before = cash(a)
	command(a, "PlaceStructure", "Stool", plot, 7, 1, 10, 0)
	check("building pays $20 back", cash(a) == before - 6 + 20, cash(a))
	before = cash(a)
	check("the first upgrade is now affordable", before >= 100 and has(a, "Wood") >= 3, before)
	command(a, "UpgradeBunker")
	check("the bunker is a Shelter", dataOf(a).bunkers[1].tier == 2)
	check("paid for, with a reward", cash(a) == before - 100 + 65 and has(a, "Scrap") >= 4, cash(a))
	check(
		"with more room",
		a:GetAttribute("BackpackCapacity") == 30
			and (a:GetAttribute("StorageCapacity") :: number) >= 20
	)
	command(a, "UpgradeBunker")
	check("the next tier needs a higher level", dataOf(a).bunkers[1].tier == 2)

	-- Invalid requests
	WalletService.grant(b, { cash = 1000, materials = { Dirt = 10, Iron = 2, Copper = 5 } })
	goToStation(b, "ResourceExchange")
	local old = valuables(b)
	command(b, "SellMaterial", "Dirt", -5)
	command(b, "SellMaterial", "Dirt", 0)
	command(b, "SellMaterial", "Dirt", 1.5)
	command(b, "SellMaterial", "Dirt", 0 / 0)
	command(b, "SellMaterial", "Dirt", math.huge)
	command(b, "SellMaterial", "Dirt", "3")
	command(b, "SellMaterial", "Gold bar", 3)
	command(b, "SellMaterial")
	command(b, "BuyMaterial", "Dirt", 3)
	command(b, "BuyMaterial", "Wood", -3)
	command(b, "BuyMaterial", "Wood", 999)
	command(b, "Refine", "Cheat", 1)
	command(b, "Refine", "SmeltIron", 3)
	command(b, "BuyTool", { "SteelShovel" } :: any)
	command(b, "BuyTool", "Excalibur")
	command(b, "EquipTool", "PowerDrill")
	command(b, "UpgradeTool", "PowerDrill")
	check("invalid requests change nothing", valuables(b) == old)
	-- A client can change its own copy of these, and the server must not care.
	b:SetAttribute("Cash", 1e9)
	command(b, "BuyMaterial", "Metal", 900)
	check("attributes are only for show", has(b, "Metal") == 0 and cash(b) == 1050)

	-- The exchange
	command(b, "SellMaterial", "Dirt", 4)
	check("the exchange pays in full", cash(b) - 1050 >= 4 and has(b, "Dirt") == 6, cash(b))
	command(b, "SellMaterial", "Dirt", 999)
	check("asking for more sells what there is", has(b, "Dirt") == 0)
	command(b, "Refine", "SmeltIron", 1)
	command(b, "Refine", "SmeltCopper", 1)
	check(
		"iron and copper become metal",
		has(b, "Metal") == 2 and has(b, "Iron") == 1 and has(b, "Copper") == 2
	)
	before = cash(b)
	command(b, "BuyMaterial", "Wood", 5)
	check("wood can be bought", has(b, "Wood") >= 5 and cash(b) < before, before - cash(b))
	before = cash(b)
	command(b, "BuyMaterial", "Wood", 60)
	check("but not more than fits", has(b, "Wood") < 60 and cash(b) == before)

	-- Tools
	goToStation(b, "ToolShop")
	before = cash(b)
	command(b, "BuyTool", "SteelShovel")
	check("a tool needs its level", dataOf(b).tools.SteelShovel == nil and cash(b) == before)
	ProgressService.addXp(b, 40)
	command(b, "BuyTool", "RepairWrench")
	check("a tool needs its materials", dataOf(b).tools.RepairWrench == nil)
	command(b, "BuyTool", "SteelShovel")
	check(
		"then it can be bought",
		dataOf(b).tools.SteelShovel == 1 and cash(b) <= before - 150 + 25
	)
	check(
		"and is in hand",
		waitFor(5, function()
			return holding(b) == "SteelShovel"
		end),
		holding(b)
	)
	before = cash(b)
	task.wait(1)
	command(b, "BuyTool", "SteelShovel")
	check("not twice", cash(b) == before)
	command(b, "UpgradeTool", "SteelShovel")
	check("an upgrade needs scrap", dataOf(b).tools.SteelShovel == 1 and cash(b) == before)
	WalletService.grant(b, { cash = 0, materials = { Scrap = 2 } })
	command(b, "UpgradeTool", "SteelShovel")
	check("with it, level 2", dataOf(b).tools.SteelShovel == 2 and cash(b) < before)
	command(b, "EquipTool", "RustyShovel")
	check(
		"the old tool can be used again",
		waitFor(5, function()
			return holding(b) == "RustyShovel"
		end)
	)
	command(b, "EquipTool", "SteelShovel")
	waitFor(5, function()
		return holding(b) == "SteelShovel"
	end)
	local plotB = PlotService.getPlotId(b) :: number
	goToCell(b, 7, 1, 10)
	command(b, "Dig", plotB, 7, 1, 11)
	check("steel opens dirt in one swing", PlotService.isOpen(plotB, 7, 1, 11))

	-- Daily reward
	before = cash(b)
	command(b, "ClaimDaily")
	check("a daily reward", cash(b) == before + 50, cash(b) - before)
	task.wait(2)
	command(b, "ClaimDaily")
	check("once a day", cash(b) == before + 50 and dataOf(b).daily.claims == 1)

	-- Achievements
	before = cash(b)
	ProgressService.record(b, "cellsDug", 100)
	check("an achievement pays", dataOf(b).achievements.Digger1 == true and cash(b) >= before + 75)
	before = cash(b)
	ProgressService.record(b, "cellsDug", 1)
	check("only once", cash(b) == before)

	-- Damage and repair
	local target = structures(b)[1] :: Model
	local id = target:GetAttribute("PlacementId") :: number
	PlotService.damageStructure(plotB, id, 30)
	local worn = target:GetAttribute("Condition") :: number?
	check("damage shows", worn ~= nil and worn < 1, worn)
	command(b, "RepairStructure", plotB, id)
	check("a shovel repairs nothing", target:GetAttribute("Condition") == worn)
	-- Phase4 buys the wrench in the shop. Here it is given.
	dataOf(b).tools.RepairWrench = 1
	command(b, "EquipTool", "RustyShovel")
	command(b, "EquipTool", "SteelShovel")
	local wrench = (b :: any).Backpack:FindFirstChild("Repair Wrench")
	local humanoid = (b.Character :: any).Humanoid :: Humanoid
	check("the wrench is in the backpack", wrench ~= nil)
	humanoid:EquipTool(wrench)
	task.wait(1)
	command(b, "RepairStructure", plotB, id)
	local mended = target:GetAttribute("Condition") :: number?
	check("the wrench repairs some of it", mended == nil or mended > (worn :: number), mended)
	command(b, "RepairStructure", plotB, id)
	check("and then the rest", target:GetAttribute("Condition") == nil)
	-- Taken back, because a tool that was never bought makes the count of owned tools change on rejoining.
	dataOf(b).tools.RepairWrench = nil
	humanoid:EquipTool((b :: any).Backpack:FindFirstChild("Steel Shovel"))

	-- Saving
	local key = SaveBackend.keyFor(b.UserId)
	memory.failNext(1, false, othersThan(b))
	check("a save survives one failure", SessionService.save(b))
	check(
		"what is stored is what b has",
		describe((memory.read(key) :: any).data) == describe(dataOf(b))
	)
	memory.failNext(1, true, othersThan(b))
	check("and a lost answer", SessionService.save(b))
	memory.failNext(4, false, othersThan(b))
	check("four failures are reported", not SessionService.save(b))
	check("b is told", b:GetAttribute("SaveState") == "Retrying")
	check("the next save works", SessionService.save(b) and b:GetAttribute("SaveState") == nil)

	-- Another server took the save of c.
	local keyC = SaveBackend.keyFor(c.UserId)
	local recordC = memory.read(keyC) :: any
	recordC.lock = { visit = "another server", at = os.time() }
	recordC.data.cash = 777
	memory.write(keyC, recordC)
	WalletService.grant(c, { cash = 5, materials = {} })
	check("a lost lock stops saving", not SessionService.save(c))
	check("c is told", c:GetAttribute("SaveState") == "Unsaved")
	check("the other server's save is untouched", (memory.read(keyC) :: any).data.cash == 777)

	-- Leaving and coming back
	command(b, "PlaceStructure", "Stool", plotB, 7, 1, 11, 2)
	local saved = table.clone(dataOf(b))
	local count = #structures(b)
	local idB = b.UserId
	Harness.leave(b)
	check(
		"the lock is given up",
		waitFor(10, function()
			return (memory.read(key) :: any).lock == nil
		end)
	)
	local record = memory.read(key) :: any
	check("the save has everything", describe(record.data) == describe(saved))
	-- Studio gives the next client an id of its own choice, so the save is put under each likely one.
	for candidate = -12, -1 do
		local other = SaveBackend.keyFor(candidate)
		if not memory.read(other) then
			memory.write(other, record)
		end
	end
	local present: { [Player]: boolean } = {}
	for _, player in Players:GetPlayers() do
		present[player] = true
	end
	StudioTestService:AddPlayers(1)
	local back: Player? = nil
	check(
		"b comes back",
		waitFor(60, function()
			for _, player in Players:GetPlayers() do
				if not present[player] and isReady(player) then
					back = player
				end
			end
			return back ~= nil
		end)
	)
	local again = assert(back)
	Harness.note(`b was {idB} and came back as {again.UserId}`)
	check("with the same data", describe(dataOf(again)) == describe(saved))
	check("the steel shovel in hand", holding(again) == "SteelShovel", holding(again))
	check("every structure", #structures(again) == count, #structures(again))
	check("and the digging", PlotService.isOpen(PlotService.getPlotId(again), 7, 1, 11))
	check(
		"the save is locked again",
		(memory.read(SaveBackend.keyFor(again.UserId)) :: any).lock ~= nil
	)
	command(again, "ClaimDaily")
	check("coming back does not repeat the daily reward", dataOf(again).daily.claims == 1)

	-- The store is down when somebody joins.
	Harness.leave(again)
	table.clear(present)
	for _, player in Players:GetPlayers() do
		present[player] = true
	end
	memory.failNext(4, false, othersThan(nil))
	StudioTestService:AddPlayers(1)
	local late: Player? = nil
	check(
		"someone joins while the store is down",
		waitFor(60, function()
			for _, player in Players:GetPlayers() do
				if not present[player] and isReady(player) then
					late = player
				end
			end
			return late ~= nil
		end)
	)
	local guest = assert(late)
	local keyGuest = SaveBackend.keyFor(guest.UserId)
	local untouched = describe(memory.read(keyGuest))
	check("they play with a new bunker", cash(guest) == 50 and carriedInTotal(guest) == 0)
	check("they are told it is not saved", guest:GetAttribute("SaveState") == "Unsaved")
	check("saving is refused", not SessionService.save(guest))
	Harness.leave(guest)
	check("their real save is untouched", describe(memory.read(keyGuest)) == untouched)
end

Harness.run("Phase3", run)
