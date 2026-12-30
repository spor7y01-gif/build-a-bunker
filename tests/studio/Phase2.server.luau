--!strict
-- Digs and builds with real clients, sending the same messages as the game's own controls. Only in
-- the place built from test.project.json. Start it from the Studio command bar:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "Phase2"))

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local StructureCatalog = require(ReplicatedStorage.Shared.Config.StructureCatalog)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local CellSet = require(ReplicatedStorage.Shared.Util.CellSet)
local Grid = require(ReplicatedStorage.Shared.Util.Grid)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Server = ServerScriptService.Server
local PlotService = require(Server.Services.PlotService)
local SessionService = require(Server.Services.SessionService)
local WalletService = require(Server.Services.WalletService)
local Harness = require(script.Parent.Harness)

local check = Harness.check
local waitFor = Harness.waitFor
local command = Harness.command

local size = GameConfig.plotCells

local function moveTo(player: Player, plotId: number, x: number, y: number, z: number)
	local character = player.Character :: Model
	character:PivotTo(PlotSpace.cellFrame(plotId, x, y, z))
	task.wait(1)
	local at = character:GetPivot().Position
	local _, cell = PlotSpace.locate(at)
	check(`{player.Name} stands in {x}, {y}, {z}`, cell == Vector3.new(x, y, z), at)
end

local function cash(player: Player): number
	return (SessionService.getData(player) :: any).cash
end

local function carried(player: Player): number
	local total = 0
	for _, count in (SessionService.getData(player) :: any).backpack do
		total += count
	end
	return total
end

-- Every structure of one kind in a plot, read from the models that clients see.
local function models(plotId: number, structureId: string): { Model }
	local found: { Model } = {}
	local contents = PlotService.getContents(plotId) :: Folder
	for _, model in (contents :: any).Structures:GetChildren() do
		if model:GetAttribute("StructureId") == structureId then
			table.insert(found, model)
		end
	end
	return found
end

local function idOf(model: Model): number
	return model:GetAttribute("PlacementId") :: number
end

local function run()
	local a, b, c = table.unpack(Harness.waitForPlayers(3))
	check(
		"everyone is ready with a tool in hand",
		waitFor(60, function()
			for _, player in { a, b, c } do
				local character = player.Character
				if
					not SessionService.isReady(player)
					or not character
					or not character:FindFirstChildOfClass("Tool")
				then
					return false
				end
			end
			return true
		end)
	)
	-- Enough to try everything. Players really start with much less.
	for _, player in { a, b, c } do
		WalletService.grant(player, { cash = 2000, materials = {} })
	end
	-- A loose tool takes over two seconds to fall out of the world.
	task.wait(4)
	for _, player in { a, b, c } do
		local character = player.Character :: Model
		local tool = character:FindFirstChildOfClass("Tool")
		local handle = tool and tool:FindFirstChild("Handle") :: BasePart?
		check(
			`{player.Name} still holds it`,
			handle and (handle.Position - character:GetPivot().Position).Magnitude < 6
		)
	end
	local plot = PlotService.getPlotId(a) :: number
	local contents = PlotService.getContents(plot) :: Folder
	check("starter furniture is there", #models(plot, "BunkBed") == 1)

	-- Digging
	command(a, "Dig", plot, 7, 1, 11)
	command(a, "Dig", plot, 7, 1, 11)
	command(a, "Dig", plot, 7, 1, 11)
	check("a cannot dig from the surface", not PlotService.isOpen(plot, 7, 1, 11))
	moveTo(a, plot, 7, 1, 10)
	moveTo(b, plot, 8, 1, 10)
	command(a, "Dig", plot, 7, 1, 11)
	check("one swing only damages the cell", not PlotService.isOpen(plot, 7, 1, 11))
	local index = Grid.toIndex(size, 7, 1, 11)
	check("damage is published", contents:GetAttribute(`Damage_{index}`) == 0.5)
	command(b, "Dig", plot, 7, 1, 11)
	check("a visitor's swing does nothing", not PlotService.isOpen(plot, 7, 1, 11))
	command(a, "Dig", plot, 7, 1, 11)
	check("the second swing opens it", PlotService.isOpen(plot, 7, 1, 11))
	check("damage is cleared", contents:GetAttribute(`Damage_{index}`) == nil)
	check(
		"what was dug is collected",
		waitFor(3, function()
			return carried(a) == 1 and a:GetAttribute("BackpackUsed") == 1
		end)
	)
	check("the visitor collected nothing", carried(b) == 0)
	command(a, "Dig", plot, 7, 2, 8)
	command(a, "Dig", plot, 7, 2, 8)
	check("the starter floor cannot be dug", not PlotService.isOpen(plot, 7, 2, 8))
	command(a, "Dig", plot, 7, 1, 13)
	command(a, "Dig", plot, 7, 1, 13)
	check("a cell with rock all around it cannot be dug", not PlotService.isOpen(plot, 7, 1, 13))
	command(a, "Dig", plot, 7.5, 1, 12)
	command(a, "Dig", plot, 0 / 0, 1, 12)
	command(a, "Dig", "1", 7, 1, 12)
	command(a, "Dig")
	check("malformed digging does nothing", not PlotService.isOpen(plot, 7, 1, 12))
	command(a, "DiscardMaterial", "Dirt")
	check("materials can be thrown away", carried(a) == 0, carried(a))

	-- Placement
	local start = cash(a)
	command(b, "PlaceStructure", "WallPanel", plot, 7, 1, 11, 0)
	check("a visitor cannot build", #models(plot, "WallPanel") == 0 and cash(b) == start)
	command(a, "PlaceStructure", "WallPanel", plot, 7, 1, 11, 1)
	local wall = models(plot, "WallPanel")[1]
	check("the owner places a wall", wall ~= nil and wall:GetAttribute("Rotation") == 1)
	check("and pays for it", cash(a) == start - 4, cash(a))
	command(a, "PlaceStructure", "WallPanel", plot, 7, 1, 11, 1)
	check("not twice in one place", #models(plot, "WallPanel") == 1 and cash(a) == start - 4)
	command(a, "PlaceStructure", "WallPanel", plot, 7, 1, 11, 3)
	check("another side of the cell is free", #models(plot, "WallPanel") == 2)
	command(a, "PlaceStructure", "Table", plot, 7, 1, 12, 0)
	command(a, "PlaceStructure", "Table", plot, 7, 1, 10, 0)
	check("not in rock, and not on top of someone", #models(plot, "Table") == 0)
	command(a, "PlaceStructure", "Table", plot, 7, 1, 11, 4)
	command(a, "PlaceStructure", "Table", plot, 7, 1, 11, -1)
	command(a, "PlaceStructure", "Tabel", plot, 7, 1, 11, 0)
	command(a, "PlaceStructure", "Table", plot, 7, 1, 11)
	command(a, "PlaceStructure", "Table", 99, 7, 1, 11, 0)
	check("malformed placement does nothing", #models(plot, "Table") == 0)
	command(a, "PlaceStructure", "WaterPurifier", plot, 7, 1, 11, 0)
	check("locked structures are refused", #models(plot, "WaterPurifier") == 0)

	-- Rotation and moving
	command(a, "PlaceStructure", "Table", plot, 7, 1, 11, 0)
	local tableModel = models(plot, "Table")[1]
	check("a table fits", tableModel ~= nil)
	local tableId = idOf(tableModel)
	command(a, "MoveStructure", plot, tableId, 7, 1, 11, 1)
	tableModel = models(plot, "Table")[1]
	local wanted = PlotSpace.structureFrame(plot, "Table", 7, 1, 11, 1)
	check(
		"it turns in place",
		tableModel:GetAttribute("Rotation") == 1
			and (tableModel:GetPivot().Position - wanted.Position).Magnitude < 0.01
			and tableModel:GetPivot().LookVector:Dot(wanted.LookVector) > 0.999
	)
	command(b, "MoveStructure", plot, tableId, 6, 1, 10, 0)
	check(
		"a visitor cannot move it",
		models(plot, "Table")[1]:GetAttribute("Cell") == Vector3.new(7, 1, 11)
	)
	command(a, "MoveStructure", plot, tableId, 6, 1, 10, 2)
	check(
		"the owner moves it",
		models(plot, "Table")[1]:GetAttribute("Cell") == Vector3.new(6, 1, 10)
	)
	command(a, "UndoBuild")
	check(
		"undo moves it back",
		models(plot, "Table")[1]:GetAttribute("Cell") == Vector3.new(7, 1, 11)
	)

	-- Permission from the owner
	command(a, "SetBuilder", b.UserId, true)
	local beforeA, beforeB = cash(a), cash(b)
	command(b, "PlaceStructure", "Stool", plot, 6, 1, 10, 0)
	check("a builder can build", #models(plot, "Stool") == 1)
	check("and pays for it", cash(b) == beforeB - 6 and cash(a) == beforeA)
	command(b, "SellStructure", plot, idOf(models(plot, "Stool")[1]))
	check("selling pays the owner", cash(a) == beforeA + 4 and cash(b) == beforeB - 6, cash(a))
	command(b, "UndoBuild")
	check("undoing the sale takes it back", #models(plot, "Stool") == 1 and cash(a) == beforeA)
	command(b, "UndoBuild")
	check("undoing the purchase returns it all", cash(b) == beforeB, cash(b))
	check("and the stool is gone", #models(plot, "Stool") == 0)
	command(b, "PlaceStructure", "Stool", plot, 6, 1, 10, 0)
	command(a, "SetBuilder", b.UserId, false)
	command(b, "UndoBuild")
	check("no undo without permission", #models(plot, "Stool") == 1)
	command(b, "SellStructure", plot, idOf(models(plot, "Stool")[1]))
	check("no selling without permission", #models(plot, "Stool") == 1)

	-- Upgrades and paint
	local wallId = idOf(models(plot, "WallPanel")[1])
	local before = cash(a)
	command(a, "UpgradeStructure", plot, wallId)
	check("an upgrade needs materials", models(plot, "WallPanel")[1]:GetAttribute("Tier") == 1)
	WalletService.grant(a, { cash = 0, materials = { Stone = 2 } })
	command(a, "UpgradeStructure", plot, wallId)
	local function wallTier(): any
		for _, model in models(plot, "WallPanel") do
			if idOf(model) == wallId then
				return model:GetAttribute("Tier")
			end
		end
		return nil
	end
	check("with them it is concrete", wallTier() == 2 and cash(a) == before - 8 and carried(a) == 0)
	command(a, "PaintStructure", plot, wallId, 7)
	local placement = PlotService.getPlacement(plot, wallId) :: BunkerLayout.Placement
	check("paint is applied", placement.paint == 7)
	command(a, "PaintStructure", plot, wallId, 30)
	command(b, "PaintStructure", plot, wallId, 1)
	placement = PlotService.getPlacement(plot, wallId) :: BunkerLayout.Placement
	check("unknown paint and visitors are refused", placement.paint == 7)
	command(a, "UndoBuild")
	command(a, "UndoBuild")
	placement = PlotService.getPlacement(plot, wallId) :: BunkerLayout.Placement
	check("undo takes back paint, then the upgrade", placement.paint == 0 and placement.tier == 1)
	check("and returns what it cost", cash(a) == before and carried(a) == 2, cash(a))
	command(a, "UpgradeStructure", plot, wallId)
	command(a, "PaintStructure", plot, wallId, 7)

	-- Support, deletion and doors
	command(a, "PlaceStructure", "WallLamp", plot, 7, 1, 11, 0)
	check("a lamp hangs on rock", #models(plot, "WallLamp") == 1)
	command(a, "Dig", plot, 7, 1, 12)
	command(a, "Dig", plot, 7, 1, 12)
	check("rock behind a lamp cannot be dug", not PlotService.isOpen(plot, 7, 1, 12))
	command(a, "SellStructure", plot, idOf(models(plot, "WallLamp")[1]))
	check("the lamp is sold", #models(plot, "WallLamp") == 0)
	command(a, "PlaceStructure", "BlastDoor", plot, 8, 1, 10, 0)
	moveTo(b, plot, 7, 1, 8)
	command(a, "PlaceStructure", "BlastDoor", plot, 8, 1, 10, 0)
	local door = models(plot, "BlastDoor")[1]
	check(
		"a door is placed once nobody stands there",
		door ~= nil and #models(plot, "BlastDoor") == 1
	)
	command(b, "ToggleDoor", plot, idOf(door))
	check("a visitor can open it", door:GetAttribute("Open") == true)
	command(a, "ToggleDoor", plot, idOf(door))
	check("and the owner can shut it", door:GetAttribute("Open") == false)
	command(a, "ToggleDoor", plot, tableId)
	check("a table is not a door", models(plot, "Table")[1]:GetAttribute("Open") == nil)
	moveTo(c, plot, 7, 1, 8)
	local owned = cash(a)
	local plotC = PlotService.getPlotId(c) :: number
	command(a, "PlaceStructure", "Stool", plotC, 7, 1, 10, 0)
	command(c, "SellStructure", plot, tableId)
	check("nobody changes another plot", cash(a) == owned and #models(plot, "Table") == 1)

	-- Saving: the same bunker comes back from what was written.
	local bunker = (SessionService.getData(a) :: any).bunkers[1]
	local function describe(): string
		local list: { string } = {}
		for _, model in (PlotService.getContents(plot) :: any).Structures:GetChildren() do
			local at = model:GetPivot()
			table.insert(
				list,
				string.format(
					"%s %s %.2f,%.2f,%.2f %.2f,%.2f r%d t%d p%d",
					model:GetAttribute("StructureId"),
					tostring(model:GetAttribute("Cell")),
					at.X,
					at.Y,
					at.Z,
					at.LookVector.X,
					at.LookVector.Z,
					model:GetAttribute("Rotation"),
					model:GetAttribute("Tier"),
					model:GetAttribute("Paint")
				)
			)
		end
		table.sort(list)
		return table.concat(list, "\n")
	end
	local built = describe()
	PlotService.release(a)
	check("the layout is saved as text", type(bunker.layout) == "string" and #bunker.layout > 0)
	Harness.note(`saved: {#bunker.layout} characters, "{bunker.layout}"`)
	check("the plot is empty", PlotService.getContents(plot) == nil)
	check("the bunker loads again", PlotService.assign(a, bunker))
	check("in the same plot", PlotService.getPlotId(a) == plot)
	check("every structure is back as it was", describe() == built, `{#string.split(built, "\n")}`)
	check("and so is the digging", PlotService.isOpen(plot, 7, 1, 11))

	-- A heavily built plot: halls on every other layer with rock between the rows, and as many
	-- structures as are allowed.
	local open = assert(CellSet.new(Grid.count(size)))
	local dug = 0
	for y = 3, size.y - 1, 2 do
		for x = 0, size.x - 1 do
			for z = 0, size.z - 1 do
				if x % 3 ~= 2 or z % 5 == 0 then
					open.add(Grid.toIndex(size, x, y, z))
					dug += 1
				end
			end
		end
	end
	local layout = BunkerLayout.new(open.has)
	for y = 3, size.y - 1, 2 do
		for x = 0, size.x - 1 do
			for z = 0, size.z - 1 do
				local structure = StructureCatalog[(x + z) % #StructureCatalog + 1]
				if not layout.placeError(structure.id, x, y, z, x % 4) then
					layout.add({
						id = layout.nextId(),
						structureId = structure.id,
						x = x,
						y = y,
						z = z,
						rotation = x % 4,
						tier = 1,
						paint = 0,
					})
				end
			end
		end
	end
	local bot: any = { UserId = -1, Name = "Bot", DisplayName = "Bot" }
	local text = layout.encode()
	local longestFrame = 0
	local frames = game:GetService("RunService").Heartbeat:Connect(function(seconds: number)
		longestFrame = math.max(longestFrame, seconds)
	end)
	local began = os.clock()
	check(
		"a heavily built plot loads",
		PlotService.assign(bot, { seed = 5, excavated = open.serialize(), layout = text, tier = 5 })
	)
	local seconds = os.clock() - began
	-- The frame that finishes the load is only reported in the next one.
	task.wait(0.2)
	frames:Disconnect()
	local botPlot = PlotService.getPlotId(bot) :: number
	local big = PlotService.getContents(botPlot) :: any
	Harness.note(
		`heavy plot: {dug} cells dug, {#layout.all()} structures, {#text} characters saved, `
			.. `{Harness.countParts(big.Cells)} cell parts, `
			.. `{Harness.countParts(big.Structures)} structure parts, `
			.. `{math.round(seconds * 1000)} ms to load, longest frame {math.round(
				longestFrame * 1000
			)} ms`
	)
	PlotService.release(bot)
end

Harness.run("Phase2", run)
