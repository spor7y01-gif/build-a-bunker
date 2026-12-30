--!strict
-- Does what the tests ask, from a real client.

local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StudioTestService = game:GetService("StudioTestService")

local function look(): any
	local errors: { string } = {}
	for _, entry in LogService:GetLogHistory() do
		if entry.messageType == Enum.MessageType.MessageError then
			table.insert(errors, entry.message)
		end
	end
	local screens: { [string]: boolean } = {}
	for _, gui in Players.LocalPlayer:WaitForChild("PlayerGui"):GetChildren() do
		if gui:IsA("ScreenGui") then
			screens[gui.Name] = gui.Enabled
		end
	end
	return { errors = errors, screens = screens }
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
