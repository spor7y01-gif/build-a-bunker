--!strict
-- Finds the player's tools and what the catalog says about them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ToolCatalog = require(Shared.Config.ToolCatalog)
local Progression = require(Shared.Util.Progression)

local localPlayer = Players.LocalPlayer

local HeldTool = {}

-- The tool in hand if it is of this kind.
function HeldTool.get(kind: "Dig" | "Repair"): (Tool?, ToolCatalog.Tool?)
	local character = localPlayer.Character
	local held = if character then character:FindFirstChildOfClass("Tool") else nil
	local toolId = if held then held:GetAttribute("ToolId") else nil
	local entry = if type(toolId) == "string" then Progression.tool(toolId) else nil
	if entry and entry.kind == kind then
		return held, entry
	end
	return nil, nil
end

-- The digging tool in use, wherever it is: in hand or in the Roblox backpack. Nil until it arrives.
function HeldTool.digging(): Tool?
	local wanted = localPlayer:GetAttribute("EquippedTool")
	for _, place in
		{
			localPlayer.Character :: Instance?,
			localPlayer:FindFirstChildOfClass("Backpack") :: Instance?,
		}
	do
		for _, child in if place then place:GetChildren() else {} do
			if child:IsA("Tool") and wanted and child:GetAttribute("ToolId") == wanted then
				return child
			end
		end
	end
	return nil
end

return HeldTool
