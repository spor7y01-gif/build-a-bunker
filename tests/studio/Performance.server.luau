--!strict
-- Measures the server and three clients while all 12 plots are as heavily built as they can be. It only fails
-- when a plot does not load: the numbers go into docs/PERFORMANCE_REPORT.md, and depend on the computer. Only
-- in the place built from test.project.json. Start it from the Studio command bar:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "Performance"))
-- It takes about three minutes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Stats = game:GetService("Stats")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Server = ServerScriptService.Server
local DisasterState = require(Server.Disasters.DisasterState)
local DisasterService = require(Server.Services.DisasterService)
local PlotService = require(Server.Services.PlotService)
local SessionService = require(Server.Services.SessionService)
local ShowcaseService = require(Server.Services.ShowcaseService)
local Harness = require(script.Parent.Harness)

local note = Harness.note
local waitFor = Harness.waitFor

local function ms(seconds: number): string
	return string.format("%.1f", seconds * 1000)
end

-- Collects the server's frames until the returned function is called, which gives them sorted.
local function record(): () -> { number }
	local times: { number } = {}
	local connection = RunService.Heartbeat:Connect(function(passed: number)
		table.insert(times, passed)
	end)
	return function(): { number }
		connection:Disconnect()
		table.sort(times)
		return times
	end
end

local function noteFrames(name: string, times: { number })
	note(
		`server, {name}: typical {ms(times[math.ceil(#times / 2)])} ms, `
			.. `99% under {ms(times[math.ceil(#times * 0.99)])} ms, longest {ms(times[#times])} ms, `
			.. `{math.round(Stats:GetTotalMemoryUsageMb())} MB`
	)
end

local function noteClient(name: string, player: Player)
	Harness.command(player, "Measure", 6)
	local seen = Harness.answer(player)
	note(
		string.format(
			"client, %s: typical %.1f ms, 99%% under %.1f ms, longest %.1f ms, %d parts, %d MB, receives %.0f KB/s",
			name,
			seen.typical,
			seen.slow,
			seen.longest,
			seen.parts,
			seen.memory,
			seen.received
		)
	)
end

-- The average and the longest of several runs.
local function clock(name: string, times: number, run: () -> ())
	local total, longest = 0, 0
	for _ = 1, times do
		local began = os.clock()
		run()
		local took = os.clock() - began
		total += took
		longest = math.max(longest, took)
		task.wait()
	end
	note(`{name}: {ms(total / times)} ms on average, {ms(longest)} ms at most`)
end

local function run()
	local a, b, c = table.unpack(Harness.waitForPlayers(3))
	waitFor(60, function()
		for _, player in { a, b, c } do
			if not SessionService.isReady(player) or not Harness.position(player) then
				return false
			end
		end
		return true
	end)
	task.wait(5)
	local stop = record()
	task.wait(8)
	noteFrames("3 new players", stop())
	noteClient("at the gate of a new bunker", a)

	local heavy = Harness.heavyBunker()
	local loads: { string } = {}
	for i = 1, #WorldConfig.plots - 3 do
		local bot: any = { UserId = -1000 - i, Name = `Bot{i}`, DisplayName = `Bot {i}` }
		stop = record()
		local began = os.clock()
		Harness.check(`heavy bunker {i} loads`, PlotService.assign(bot, table.clone(heavy.bunker)))
		local took = os.clock() - began
		task.wait(0.3)
		local times = stop()
		table.insert(loads, `{ms(took)}/{ms(times[#times])}`)
		task.wait(1)
	end
	note(`loading, in all / longest frame, in ms: {table.concat(loads, ", ")}`)

	task.wait(10)
	stop = record()
	task.wait(10)
	noteFrames("9 heavy bunkers", stop())
	noteClient("in the same place", a)

	local plot = WorldConfig.plots[#WorldConfig.plots].id
	local id = PlotService.getPlacements(plot)[1].id
	clock("what a bunker can do, worked out again", 10, function()
		PlotService.damageStructure(plot, id, 0.01)
		PlotService.getReport(plot)
	end)
	local owner = PlotService.getOwner(plot) :: Player
	clock("writing a bunker back for a save", 10, function()
		PlotService.writeBack(owner)
	end)
	clock("the showcase", 3, ShowcaseService.refresh);

	(a.Character :: Model):PivotTo(PlotSpace.cellFrame(plot, 7, 5, 7))
	task.wait(10)
	noteClient("inside a heavy bunker", a)

	waitFor(20, function()
		return DisasterState.phase() == "Calm"
	end)
	for _, name in { "Earthquake", "FlashFlood", "Thunderstorm" } do
		if DisasterService.request(name, { preparation = 2, active = 12, recovery = 2 }) then
			waitFor(15, function()
				return DisasterState.phase() == "Active"
			end)
			stop = record()
			noteClient(`outside, in the {name}`, b)
			waitFor(30, function()
				return DisasterState.phase() ~= "Active"
			end)
			noteFrames(name, stop())
			waitFor(30, function()
				return DisasterState.phase() == "Calm"
			end)
			task.wait(1)
		end
	end
end

Harness.run("Performance", run)
