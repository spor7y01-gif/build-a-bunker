--!strict
-- Where the server stands between disasters. Clients read it as attributes on ReplicatedStorage.Disaster:
-- Phase, DisasterId, EndsAt (in Workspace:GetServerTimeNow() seconds) and Count, which goes up with each
-- disaster. Only DisasterService changes it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

export type Phase = "Calm" | "Preparation" | "Active" | "Recovery"

local DisasterState = {}

local current: Phase = "Calm"
local published = Instance.new("Configuration")
published.Name = "Disaster"
published:SetAttribute("Phase", "Calm")
published:SetAttribute("Count", 0)

function DisasterState.phase(): Phase
	return current
end

-- `seconds` is how long the phase lasts, or nil while the server waits for players.
function DisasterState.set(phase: Phase, disasterId: string?, seconds: number?)
	-- Phase goes last, because clients act on it.
	published:SetAttribute("DisasterId", disasterId)
	published:SetAttribute(
		"EndsAt",
		if seconds then Workspace:GetServerTimeNow() + seconds else nil
	)
	if phase == "Preparation" then
		published:SetAttribute("Count", published:GetAttribute("Count") :: number + 1)
	end
	current = phase
	published:SetAttribute("Phase", phase)
end

function DisasterState.publish()
	published.Parent = ReplicatedStorage
end

return DisasterState
