--!strict
-- Marks a tool as in use, so that other players see it swing. This is only for looks. Digging has its
-- own request, which the server checks.

local Players = game:GetService("Players")

-- A quick tap still lasts long enough to reach every client as "on" and then "off".
local SHORTEST_USE_SECONDS = 0.15

local ToolUseService = { Name = "ToolUseService" }

local watched: { [Tool]: boolean } = {}

local function watchTool(tool: Tool)
	if watched[tool] or tool:GetAttribute("AssetId") == nil then
		return
	end
	watched[tool] = true
	local uses = 0
	tool.Activated:Connect(function()
		uses += 1
		tool:SetAttribute("InUse", true)
	end)
	tool.Deactivated:Connect(function()
		local use = uses
		task.delay(SHORTEST_USE_SECONDS, function()
			if use == uses then
				tool:SetAttribute("InUse", false)
			end
		end)
	end)
	tool.Unequipped:Connect(function()
		uses += 1
		tool:SetAttribute("InUse", false)
	end)
	tool.Destroying:Connect(function()
		watched[tool] = nil
	end)
end

local function watchCharacter(character: Model)
	local function add(child: Instance)
		if child:IsA("Tool") then
			watchTool(child)
		end
	end
	character.ChildAdded:Connect(add)
	for _, child in character:GetChildren() do
		add(child)
	end
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
end

function ToolUseService.Start()
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

return ToolUseService
