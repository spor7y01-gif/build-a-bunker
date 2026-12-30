--!strict
-- The client's only route to the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkController = { Name = "NetworkController" }

function NetworkController.send(name: string, ...: any)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
	assert(remote:IsA("RemoteEvent"), `"{name}" is not a RemoteEvent`)
	remote:FireServer(...)
end

-- Short lines from the server for the player to read. `kind` is "Good" or "Bad".
function NetworkController.onNotice(listener: (kind: string, message: string) -> ())
	task.spawn(function()
		local notice = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notice")
		assert(notice:IsA("RemoteEvent"), "Notice is not a RemoteEvent")
		notice.OnClientEvent:Connect(listener)
	end)
end

return NetworkController
