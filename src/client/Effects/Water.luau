--!strict
-- Draws flood water: one sheet over the surface, and one in each flooded bunker. The rock around the
-- rooms hides the rest of a bunker's sheet.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local WorldConfig = require(Shared.Config.WorldConfig)
local PlotSpace = require(Shared.Util.PlotSpace)

local COLOR = Color3.fromHex("#3F9BC4")
local THICKNESS = 0.4
-- The server moves the water a few times a second. This share of the gap closes each second.
local FOLLOW_SPEED = 4
local SURFACE_RISE_STUDS_PER_SECOND = 0.25
local SEARCH_SECONDS = 0.5

type Sheet = { part: Part, y: number }

local Water = {}

local bunkers: { [number]: Instance } = {}
local sheets: { [number]: Sheet } = {}
local surface: Part
local surfaceGoal = 0
local surfaceNow = 0
local under: ColorCorrectionEffect

local function newPart(name: string, width: number, depth: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Reflectance = 0.08
	part.Transparency = 0.35
	part.Color = COLOR
	part.Size = Vector3.new(width, THICKNESS, depth)
	return part
end

-- How deep the surface stands under water. 0 lets it drain.
function Water.setSurface(studs: number)
	surfaceGoal = studs
end

local function step(deltaTime: number)
	local eye = Workspace.CurrentCamera.CFrame.Position
	local plotId, cell = PlotSpace.locate(eye)
	local isUnder = false

	for _, site in WorldConfig.plots do
		local id = site.id
		local contents = bunkers[id]
		local goal = if contents and contents.Parent then contents:GetAttribute("WaterY") else nil
		local sheet = sheets[id]
		if type(goal) ~= "number" then
			if sheet then
				sheet.part:Destroy()
				sheets[id] = nil
			end
			continue
		end
		if not sheet then
			local size = GameConfig.plotCells
			local part = newPart(
				"FloodWater",
				size.x * GameConfig.cellSizeStuds - 0.2,
				size.z * GameConfig.cellSizeStuds - 0.2
			)
			part.Parent = Workspace
			sheet = { part = part, y = goal }
			sheets[id] = sheet
		end
		sheet.y += (goal - sheet.y) * math.min(1, FOLLOW_SPEED * deltaTime)
		sheet.part.CFrame = PlotSpace.origin(id) * CFrame.new(0, sheet.y - THICKNESS / 2, 0)
		isUnder = isUnder or (plotId == id and cell ~= nil and eye.Y < sheet.y)
	end

	local change = SURFACE_RISE_STUDS_PER_SECOND * deltaTime
	surfaceNow = math.clamp(surfaceGoal, surfaceNow - change, surfaceNow + change)
	surface.Parent = if surfaceNow > 0 then Workspace else nil
	surface.CFrame = CFrame.new(0, surfaceNow - THICKNESS / 2, 0)
	under.Enabled = isUnder or (cell == nil and eye.Y > 0 and eye.Y < surfaceNow)
end

function Water.start()
	local width = WorldConfig.groundHalfStuds * 2
	surface = newPart("SurfaceWater", width, width)
	under = Instance.new("ColorCorrectionEffect")
	under.Name = "Underwater"
	under.Enabled = false
	under.TintColor = Color3.fromHex("#7FC4E8")
	under.Brightness = -0.08
	under.Parent = Lighting
	RunService.PreRender:Connect(step)
	task.spawn(function()
		while true do
			-- Bunkers come and go with their owners.
			local world = Workspace:FindFirstChild("World")
			for _, site in WorldConfig.plots do
				local known = bunkers[site.id]
				if world and (not known or not known.Parent) then
					bunkers[site.id] = world:FindFirstChild(`Bunker{site.id}`) :: Instance
				end
			end
			task.wait(SEARCH_SECONDS)
		end
	end)
end

return Water
