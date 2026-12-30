--!strict
-- The client's only route to the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkController = { Name = "NetworkController" }

function NetworkController.send(name: string, ...: any)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
	assert(remote:IsA("RemoteEvent"), `"{name}" is not a RemoteEvent`)
	remote:FireServer(...)
end

-- Runs the listener for each message of this name from the server. NetworkService lists them.
function NetworkController.listen(name: string, listener: (...any) -> ())
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
		assert(remote:IsA("RemoteEvent"), `"{name}" is not a RemoteEvent`)
		remote.OnClientEvent:Connect(listener)
	end)
end

-- Short lines from the server for the player to read. `kind` is "Good" or "Bad".
function NetworkController.onNotice(listener: (kind: string, message: string) -> ())
	NetworkController.listen("Notice", listener)
end

return NetworkController
