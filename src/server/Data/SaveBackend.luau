--!strict
-- Picks where player data is kept: Roblox's data store, or memory in an unpublished place in Studio,
-- where the data store does not exist.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SaveConfig = require(ReplicatedStorage.Shared.Config.SaveConfig)
local MemoryStore = require(script.Parent.MemoryStore)
local ProfileStore = require(script.Parent.ProfileStore)

type Record = ProfileStore.Record

local SaveBackend = {}

-- Set only while the stand-in is in use. The Studio tests look inside it.
SaveBackend.memory = nil :: MemoryStore.MemoryStore?

local function dataStore(): ProfileStore.Backend
	local store: DataStore? = nil
	return {
		update = function(key: string, transform: (old: Record?) -> Record?, userId: number)
			-- Fetched here because it can fail, and failures are retried around this call.
			local open = store
				or DataStoreService:GetDataStore(
					if RunService:IsStudio()
						then SaveConfig.studioStoreName
						else SaveConfig.storeName
				)
			store = open
			open:UpdateAsync(key, function(old: any): (any, any)
				local new = transform(old)
				if new == nil then
					return nil, nil
				end
				-- Roblox needs the id to find and delete a player's data when they ask for that.
				return new, { userId }
			end)
		end,
	}
end

function SaveBackend.open(): ProfileStore.Backend
	if RunService:IsStudio() and game.GameId == 0 then
		local memory = MemoryStore.new(function(value: any): string
			return HttpService:JSONEncode(value)
		end, function(text: string): any
			return HttpService:JSONDecode(text)
		end)
		SaveBackend.memory = memory
		print("[SaveBackend] this place is not published, so saves last only until the test stops")
		return memory.backend
	end
	return dataStore()
end

-- The user id is spelled out so that Roblox can match the key for deletion requests.
function SaveBackend.keyFor(userId: number): string
	return `User_{userId}`
end

return SaveBackend
