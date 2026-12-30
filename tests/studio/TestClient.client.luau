--!strict
-- Does what the tests ask, from a real client.

local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local StudioTestService = game:GetService("StudioTestService")
local Workspace = game:GetService("Workspace")

-- The last thing the server said, by name.
local LISTENED =
	{ "SocialRequest", "TradeState", "ContestResult", "DisasterResult", "Board", "Notice" }
local received: { [string]: any } = {}

local function look(): any
	local errors: { string } = {}
	for _, entry in LogService:GetLogHistory() do
		-- Roblox's own chat and player list sometimes fail when a test client starts.
		local isOurs = not string.find(entry.message, "PlayerScripts.ChatScript", 1, true)
			and string.sub(entry.message, 1, 8) ~= "[Roblox]"
		if entry.messageType == Enum.MessageType.MessageError and isOurs then
			table.insert(errors, entry.message)
		end
	end
	local screens: { [string]: boolean } = {}
	for _, gui in Players.LocalPlayer:WaitForChild("PlayerGui"):GetChildren() do
		if gui:IsA("ScreenGui") then
			screens[gui.Name] = gui.Enabled
		end
	end
	return { errors = errors, screens = screens, received = received }
end

for _, name in LISTENED do
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name) :: RemoteEvent
		remote.OnClientEvent:Connect(function(first: any, _, third: any)
			received[name] = if name == "Board" then third else first
		end)
	end)
end

-- What a cheater might do: every message the game knows, with values that make no sense.
local function flood()
	local garbage: { any } = {
		0 / 0,
		math.huge,
		-1,
		0,
		1e15,
		"",
		"Wood",
		string.rep("x", 5000),
		{ 1, 2 },
		{ id = { id = "x" } },
		true,
		Workspace,
		Vector3.new(0 / 0, 0, 0),
	}
	for _, remote in ReplicatedStorage:WaitForChild("Remotes"):GetChildren() do
		for _, value in garbage do
			for count = 1, 7 do
				(remote :: RemoteEvent):FireServer(table.unpack(table.create(count, value)))
			end
			-- The rate limit lets few of them through, so give it a moment now and then.
			task.wait(0.02)
		end
	end
end

-- How long the frames of this client take for a while, in milliseconds.
local function measure(seconds: number): any
	local times: { number } = {}
	local connection = RunService.Heartbeat:Connect(function(passed: number)
		table.insert(times, passed * 1000)
	end)
	task.wait(seconds)
	connection:Disconnect()
	table.sort(times)
	local parts = 0
	for _, item in Workspace:GetDescendants() do
		parts += if item:IsA("BasePart") then 1 else 0
	end
	return {
		typical = times[math.ceil(#times / 2)],
		slow = times[math.ceil(#times * 0.99)],
		longest = times[#times],
		parts = parts,
		memory = Stats:GetTotalMemoryUsageMb(),
		received = Stats.DataReceiveKbps,
	}
end

local commands = ReplicatedStorage:WaitForChild("TestCommand") :: RemoteEvent
commands.OnClientEvent:Connect(function(name: string, ...: any)
	if name == "Leave" then
		StudioTestService:LeaveTest()
	elseif name == "Flood" then
		flood()
		commands:FireServer()
	elseif name == "Measure" then
		commands:FireServer(measure(...))
	elseif name == "Look" then
		commands:FireServer(look())
	else
		local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name) :: RemoteEvent
		remote:FireServer(...)
		commands:FireServer()
	end
end)
