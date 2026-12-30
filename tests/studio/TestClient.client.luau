--!strict
-- Does what Phase1.server.luau asks, from a real client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StudioTestService = game:GetService("StudioTestService")

local commands = ReplicatedStorage:WaitForChild("TestCommand") :: RemoteEvent
commands.OnClientEvent:Connect(function(name: string, ...: any)
	if name == "Leave" then
		StudioTestService:LeaveTest()
	else
		local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name) :: RemoteEvent
		remote:FireServer(...)
		commands:FireServer()
	end
end)
