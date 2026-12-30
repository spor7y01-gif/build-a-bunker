--!strict
-- Repairing from the player's side: asks the server to fix the structure being pointed at while a
-- repair tool is in use.

local Players = game:GetService("Players")

local Aim = require(script.Parent.Parent.Aim)
local DamageMarkers = require(script.Parent.Parent.DamageMarkers)
local HeldTool = require(script.Parent.Parent.HeldTool)
local DeviceController = require(script.Parent.DeviceController)
local NetworkController = require(script.Parent.NetworkController)

local localPlayer = Players.LocalPlayer

local RepairController = { Name = "RepairController" }

local using = false
local swinging = false

local function swing()
	if swinging then
		return
	end
	swinging = true
	repeat
		local _, entry = HeldTool.get("Repair")
		if not entry then
			break
		end
		local target = Aim.cast(DeviceController.current() == "Gamepad")
		local structure = if target then target.structure else nil
		if structure and structure:GetAttribute("Condition") then
			NetworkController.send(
				"RepairStructure",
				structure:GetAttribute("PlotId"),
				structure:GetAttribute("PlacementId")
			)
		end
		task.wait(entry.cooldownSeconds)
	until not using
	swinging = false
end

local function watchCharacter(character: Model)
	local function watch(child: Instance)
		if child:IsA("Tool") and not child:GetAttribute("RepairWatched") then
			child:SetAttribute("RepairWatched", true)
			child.Activated:Connect(function()
				if HeldTool.get("Repair") then
					using = true
					swing()
				end
			end)
			child.Deactivated:Connect(function()
				using = false
			end)
			child.Unequipped:Connect(function()
				using = false
			end)
		end
	end
	character.ChildAdded:Connect(watch)
	for _, child in character:GetChildren() do
		watch(child)
	end
end

function RepairController.Start()
	DamageMarkers.start(localPlayer:WaitForChild("PlayerGui"))
	localPlayer.CharacterAdded:Connect(watchCharacter)
	if localPlayer.Character then
		watchCharacter(localPlayer.Character)
	end
end

return RepairController
