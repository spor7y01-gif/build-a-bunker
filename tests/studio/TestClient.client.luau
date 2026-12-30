--!strict
-- Does what the tests ask, from a real client.

local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StudioTestService = game:GetService("StudioTestService")

-- The last thing the server said, by name.
local LISTENED = { "SocialRequest", "TradeState", "ContestResult", "DisasterResult", "Board" }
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

local commands = ReplicatedStorage:WaitForChild("TestCommand") :: RemoteEvent
commands.OnClientEvent:Connect(function(name: string, ...: any)
	if name == "Leave" then
		StudioTestService:LeaveTest()
	elseif name == "Look" then
		commands:FireServer(look())
	else
		local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name) :: RemoteEvent
		remote:FireServer(...)
		commands:FireServer()
	end
end)
