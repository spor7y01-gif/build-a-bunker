--!strict
-- What the Studio tests share: a list of checks, and commands that real clients carry out through
-- TestClient.client.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StudioTestService = game:GetService("StudioTestService")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local StructureCatalog = require(ReplicatedStorage.Shared.Config.StructureCatalog)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local CellSet = require(ReplicatedStorage.Shared.Util.CellSet)
local Grid = require(ReplicatedStorage.Shared.Util.Grid)

local Harness = {}

local lines: { string } = {}
local failures = 0

local commands = Instance.new("RemoteEvent")
commands.Name = "TestCommand"
local acknowledged: { [Player]: number } = {}
local answers: { [Player]: any } = {}

function Harness.note(text: string)
	table.insert(lines, text)
end

function Harness.check(name: string, ok: any, detail: any?)
	if not ok then
		failures += 1
	end
	Harness.note(
		`{if ok then "ok  " else "FAIL"} {name}{if detail ~= nil then ` ({detail})` else ""}`
	)
end

function Harness.waitFor(seconds: number, condition: () -> any): boolean
	local deadline = os.clock() + seconds
	repeat
		if condition() then
			return true
		end
		task.wait(0.1)
	until os.clock() > deadline
	return false
end

-- Sends one of the game's own messages from a real client. Returns once the client has sent it and
-- the server has had time to act on it. Test clients in the background can take seconds to answer.
function Harness.command(player: Player, name: string, ...: any)
	local expected = (acknowledged[player] or 0) + 1
	commands:FireClient(player, name, ...)
	local answered = Harness.waitFor(30, function()
		return acknowledged[player] == expected
	end)
	assert(answered, `{player.Name} did not run {name}`)
	task.wait(0.5)
end

-- What a client's screen has: which screens exist and whether each is enabled, and its errors so far.
function Harness.look(player: Player): { errors: { string }, screens: { [string]: boolean } }
	Harness.command(player, "Look")
	return answers[player]
end

-- What a client said to its last command.
function Harness.answer(player: Player): any
	return answers[player]
end

function Harness.leave(player: Player)
	commands:FireClient(player, "Leave")
	Harness.check(
		`{player.Name} leaves`,
		Harness.waitFor(20, function()
			return player.Parent == nil
		end)
	)
	task.wait(1)
end

function Harness.position(player: Player): Vector3?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and character.Parent and humanoid and humanoid.Health > 0 then
		return character:GetPivot().Position
	end
	return nil
end

-- A saved bunker that is as heavy as it can be: halls on every other layer, with as many structures as are
-- allowed.
function Harness.heavyBunker(): { bunker: any, dug: number, structures: number }
	local size = GameConfig.plotCells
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
	return {
		bunker = { seed = 5, excavated = open.serialize(), layout = layout.encode(), tier = 5 },
		dug = dug,
		structures = #layout.all(),
	}
end

function Harness.countParts(root: Instance): number
	local count = 0
	for _, child in root:GetDescendants() do
		if child:IsA("BasePart") then
			count += 1
		end
	end
	return count
end

function Harness.waitForPlayers(count: number): { Player }
	Harness.check(
		`{count} players join`,
		Harness.waitFor(40, function()
			return #Players:GetPlayers() == count
		end)
	)
	return Players:GetPlayers()
end

-- Runs the test if it is the one that was asked for, then ends the Studio test with a report.
function Harness.run(name: string, test: () -> ())
	if StudioTestService:GetTestArgs() ~= name then
		return
	end
	commands.OnServerEvent:Connect(function(player: Player, answer: any)
		answers[player] = answer
		acknowledged[player] = (acknowledged[player] or 0) + 1
	end)
	commands.Parent = ReplicatedStorage

	local ok, message = xpcall(test, debug.traceback)
	if not ok then
		failures += 1
		Harness.note(`FAIL stopped early: {message}`)
	end
	Harness.note(if failures == 0 then "PASSED" else `{failures} FAILED`)
	local report = table.concat(lines, "\n")
	print(report)
	StudioTestService:EndTest(report)
end

return Harness
