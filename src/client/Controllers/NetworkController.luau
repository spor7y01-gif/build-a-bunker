--!strict
-- The client's only route to the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkController = { Name = "NetworkController" }

function NetworkController.send(name: string, ...: any)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
	assert(remote:IsA("RemoteEvent"), `"{name}" is not a RemoteEvent`)
	remote:FireServer(...)
end

return NetworkController
