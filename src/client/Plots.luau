--!strict
-- Finds plots by who lives there, from the state the server publishes in ReplicatedStorage.PlotStates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local localPlayer = Players.LocalPlayer

local Plots = {}

local friends: { [number]: boolean } = {}

-- The state of a player's plot, or nil when they have none.
function Plots.of(userId: number): Configuration?
	local states = ReplicatedStorage:FindFirstChild("PlotStates")
	for _, state in if states then states:GetChildren() else {} do
		if state:GetAttribute("OwnerUserId") == userId then
			return state :: Configuration
		end
	end
	return nil
end

-- Whether this player is a Roblox friend. False until the answer has arrived.
function Plots.isFriend(player: Player): boolean
	local known = friends[player.UserId]
	if known == nil then
		friends[player.UserId] = false
		task.spawn(function()
			local ok, isFriend = pcall(localPlayer.IsFriendsWithAsync, localPlayer, player.UserId)
			friends[player.UserId] = ok and isFriend
		end)
	end
	return known == true
end

-- Whether this client may go into the bunker of this plot, only to choose which button to show.
function Plots.mayVisit(state: Configuration): boolean
	local owner = Players:GetPlayerByUserId(state:GetAttribute("OwnerUserId") :: number)
	if state:GetAttribute(`Blocked_{localPlayer.UserId}`) then
		return false
	elseif state:GetAttribute(`Builder_{localPlayer.UserId}`) then
		return true
	end
	local visits = state:GetAttribute("Visits") or "Everyone"
	return visits == "Everyone" or (visits == "Friends" and owner ~= nil and Plots.isFriend(owner))
end

return Plots
