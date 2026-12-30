--!strict
-- Changes the light, air and weather for a disaster, and back. Only this client sees it. Underground
-- the weather stops and the light stays as it was, so bunkers remain readable.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DisasterCatalog = require(Shared.Config.DisasterCatalog)
local Audio = require(script.Parent.Audio)

local FADE = TweenInfo.new(5, Enum.EasingStyle.Sine)
local CLOUD_HEIGHT = 34
local CLOUD_SIZE = 90
local RAIN_RATE = 700
local SNOW_RATE = 260
-- Phones draw this share of the weather.
local TOUCH_SHARE = 0.45
local UNDERGROUND_WIND_SHARE = 0.25

local Sky = {}

local atmosphere: Atmosphere
local tint: ColorCorrectionEffect
local clouds: Clouds
local cloud: Part
local emitters: { [string]: ParticleEmitter } = {}
local wind = Audio.loop("StormWind")
local current: DisasterCatalog.Sky? = nil
local calm: { [Instance]: { [string]: any } } = {}

local function precipitation(name: string, rate: number, change: (ParticleEmitter) -> ())
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	emitter.LightInfluence = 0.2
	emitter.Rate = if UserInputService.PreferredInput == Enum.PreferredInput.Touch
		then rate * TOUCH_SHARE
		else rate
	change(emitter)
	emitter.Parent = cloud
	emitters[name] = emitter
end

local function step()
	local sky = current
	local camera = Workspace.CurrentCamera
	local above = camera.CFrame.Position.Y > 0
	for name, emitter in emitters do
		emitter.Enabled = sky ~= nil and above and sky.precipitation == name
	end
	if sky then
		cloud.CFrame = CFrame.new(camera.CFrame.Position + Vector3.yAxis * CLOUD_HEIGHT)
	end
	wind.setShare(
		if not sky
			then 0
			elseif above then sky.windVolume
			else sky.windVolume * UNDERGROUND_WIND_SHARE
	)
end

-- Nil brings the normal day back.
function Sky.set(sky: DisasterCatalog.Sky?)
	if sky == current then
		return
	end
	current = sky
	local goals = calm
	if sky then
		goals = {
			[Lighting :: Instance] = {
				ClockTime = sky.clockTime,
				Brightness = sky.brightness,
				OutdoorAmbient = Color3.fromHex(sky.ambientHex),
			},
			[atmosphere :: Instance] = {
				Color = Color3.fromHex(sky.airHex),
				Density = sky.airDensity,
				Haze = sky.airHaze,
			},
			[tint :: Instance] = { TintColor = Color3.fromHex(sky.tintHex) },
			[clouds :: Instance] = { Cover = 1, Color = Color3.fromHex(sky.cloudHex) },
		}
	end
	for instance, properties in goals do
		TweenService:Create(instance, FADE, properties):Play()
	end
end

function Sky.start()
	atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Parent = Lighting
	tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "DisasterTint"
	tint.Parent = Lighting
	clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0
	clouds.Density = 1
	clouds.Parent = Workspace.Terrain
	calm = {
		[Lighting :: Instance] = {
			ClockTime = Lighting.ClockTime,
			Brightness = Lighting.Brightness,
			OutdoorAmbient = Lighting.OutdoorAmbient,
		},
		[atmosphere :: Instance] = {
			Color = atmosphere.Color,
			Density = atmosphere.Density,
			Haze = atmosphere.Haze,
		},
		[tint :: Instance] = { TintColor = Color3.new(1, 1, 1) },
		[clouds :: Instance] = { Cover = 0, Color = Color3.new(1, 1, 1) },
	}

	cloud = Instance.new("Part")
	cloud.Name = "Weather"
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.CanQuery = false
	cloud.CanTouch = false
	cloud.CastShadow = false
	cloud.Transparency = 1
	cloud.Size = Vector3.new(CLOUD_SIZE, 1, CLOUD_SIZE)
	precipitation("Rain", RAIN_RATE, function(emitter: ParticleEmitter)
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
		emitter.Color = ColorSequence.new(Color3.fromHex("#BFD6E8"))
		emitter.Transparency = NumberSequence.new(0.35)
		emitter.Size = NumberSequence.new(0.9)
		emitter.Squash = NumberSequence.new(2.2)
		emitter.Speed = NumberRange.new(85, 95)
		emitter.Lifetime = NumberRange.new(0.42, 0.5)
	end)
	precipitation("Snow", SNOW_RATE, function(emitter: ParticleEmitter)
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color = ColorSequence.new(Color3.new(1, 1, 1))
		emitter.Transparency = NumberSequence.new(0.15)
		emitter.Size = NumberSequence.new(0.35, 0.5)
		emitter.Speed = NumberRange.new(14, 22)
		emitter.Acceleration = Vector3.new(16, 0, 6)
		emitter.SpreadAngle = Vector2.new(20, 20)
		emitter.Lifetime = NumberRange.new(2, 3)
	end)
	cloud.Parent = Workspace
	RunService.PreRender:Connect(step)
end

return Sky
