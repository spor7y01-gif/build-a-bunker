--!strict
-- Builds the shared surface before anyone can spawn on it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local SurfaceBuilder = require(script.Parent.Parent.World.SurfaceBuilder)

local WorldService = { Name = "WorldService" }

local world: Folder? = nil
local hubSpawn: SpawnLocation? = nil

function WorldService.getFolder(): Folder
	return assert(world, "the world is not built yet")
end

function WorldService.getHubSpawn(): SpawnLocation
	return assert(hubSpawn, "the world is not built yet")
end

-- First in the service list, so other services can rely on the world in their own Init.
function WorldService.Init()
	-- SpawnService spawns players once their plot is ready.
	Players.CharacterAutoLoads = false

	-- The Baseplate template would fill the bunkers.
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "World"
	hubSpawn = SurfaceBuilder.build(folder)
	folder.Parent = Workspace
	world = folder

	if Players.MaxPlayers > #WorldConfig.plots then
		warn(
			`[WorldService] the server allows {Players.MaxPlayers} players but has {#WorldConfig.plots} plots; `
				.. "extra players can only visit"
		)
	end
end

return WorldService
