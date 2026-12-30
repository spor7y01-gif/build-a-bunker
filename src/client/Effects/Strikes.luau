--!strict
-- Things that hit: a ring shows where and when, and then lightning, a meteor or a crack arrives. The
-- server does the damage at the same moment. Only what is near this player is drawn.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Audio = require(script.Parent.Audio)
local Shake = require(script.Parent.Shake)

local FAR_STUDS = 420
local HEAR_STUDS = 380
local SHAKE_STUDS = 130
local METEOR_START = Vector3.new(70, 190, 50)
local METEOR_SECONDS = 1.1
local BOLT_HEIGHT = 170
local BOLT_PIECES = 6

local Strikes = {}

type Style = { ringHex: string, sound: string, shake: number }
local styles: { [string]: Style } = {
	Lightning = { ringHex = "#CFE0FF", sound = "Thunder", shake = 0.5 },
	Meteor = { ringHex = "#FF6A3D", sound = "Impact", shake = 1.4 },
	Crack = { ringHex = "#E0A060", sound = "Rockfall", shake = 0.3 },
}

local function part(name: string, size: Vector3, frame: CFrame, colorHex: string): Part
	local new = Instance.new("Part")
	new.Name = name
	new.Anchored = true
	new.CanCollide = false
	new.CanQuery = false
	new.CanTouch = false
	new.CastShadow = false
	new.Material = Enum.Material.Neon
	new.Color = Color3.fromHex(colorHex)
	new.Size = size
	new.CFrame = frame
	new.Parent = Workspace
	return new
end

local function fade(object: BasePart, seconds: number, goals: { [string]: any })
	goals.Transparency = 1
	TweenService:Create(object, TweenInfo.new(seconds), goals):Play()
	Debris:AddItem(object, seconds)
end

local function distanceTo(position: Vector3): number
	return (Workspace.CurrentCamera.CFrame.Position - position).Magnitude
end

local function boom(position: Vector3, style: Style)
	local distance = distanceTo(position)
	Audio.play(style.sound, 1 - distance / HEAR_STUDS, 0.9 + math.random() * 0.2)
	if distance < SHAKE_STUDS then
		Shake.add(style.shake * (1 - distance / SHAKE_STUDS), 0.6)
	end
end

-- A flat disc that fills up until the hit. Neon and bright, so it reads at a glance.
local function warnAt(position: Vector3, radius: number, seconds: number, colorHex: string)
	local flat = CFrame.new(position + Vector3.yAxis * 0.15) * CFrame.Angles(0, 0, math.pi / 2)
	local rim = part("StrikeRim", Vector3.new(0.1, radius * 2, radius * 2), flat, colorHex)
	rim.Shape = Enum.PartType.Cylinder
	rim.Transparency = 0.75
	local fill = part("StrikeFill", Vector3.new(0.2, 1, 1), flat, colorHex)
	fill.Shape = Enum.PartType.Cylinder
	fill.Transparency = 0.35
	TweenService:Create(
		fill,
		TweenInfo.new(seconds, Enum.EasingStyle.Linear),
		{ Size = Vector3.new(0.2, radius * 2, radius * 2) }
	):Play()
	Debris:AddItem(rim, seconds)
	Debris:AddItem(fill, seconds)
end

local function burst(position: Vector3, radius: number, colorHex: string)
	local ball = part("Burst", Vector3.one * 2, CFrame.new(position), colorHex)
	ball.Shape = Enum.PartType.Ball
	ball.Transparency = 0.2
	fade(ball, 0.45, { Size = Vector3.one * radius * 1.6 })
end

local function lightning(position: Vector3)
	local from = position + Vector3.new(math.random(-20, 20), BOLT_HEIGHT, math.random(-20, 20))
	local last = from
	for i = 1, BOLT_PIECES do
		local at = from:Lerp(position, i / BOLT_PIECES)
		if i < BOLT_PIECES then
			at += Vector3.new(math.random(-9, 9), 0, math.random(-9, 9))
		end
		local middle = last:Lerp(at, 0.5)
		local piece = part(
			"Bolt",
			Vector3.new(0.9, 0.9, (at - last).Magnitude),
			CFrame.lookAt(middle, at),
			"#E8F0FF"
		)
		fade(piece, 0.35, {})
		last = at
	end
	local light = Instance.new("PointLight")
	light.Range = 60
	light.Brightness = 6
	light.Color = Color3.fromHex("#CFE0FF")
	light.Parent = part("Flash", Vector3.one, CFrame.new(position + Vector3.yAxis * 5), "#E8F0FF")
	fade(light.Parent :: Part, 0.3, {})
end

local function meteor(position: Vector3, seconds: number)
	local flight = math.min(METEOR_SECONDS, seconds)
	task.wait(seconds - flight)
	local rock = part("Meteor", Vector3.one * 6, CFrame.new(position + METEOR_START), "#FF7A3D")
	rock.Shape = Enum.PartType.Ball
	local fire = Instance.new("ParticleEmitter")
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new(Color3.fromHex("#FFC27A"), Color3.fromHex("#6B4038"))
	fire.LightEmission = 0.6
	fire.Size = NumberSequence.new(6, 1)
	fire.Transparency = NumberSequence.new(0.1, 1)
	fire.Lifetime = NumberRange.new(0.5, 0.8)
	fire.Speed = NumberRange.new(2, 4)
	fire.Rate = 50
	fire.Parent = rock
	TweenService
		:Create(
			rock,
			TweenInfo.new(flight, Enum.EasingStyle.Linear),
			{ CFrame = CFrame.new(position) }
		)
		:Play()
	Debris:AddItem(rock, flight)
	task.wait(flight)
end

function Strikes.strike(style: string, position: Vector3, radius: number, landsAt: number)
	local look = styles[style]
	if not look or distanceTo(position) > FAR_STUDS then
		return
	end
	-- Slow messages arrive with less time left.
	local seconds = math.max(0.05, landsAt - Workspace:GetServerTimeNow())
	warnAt(position, radius, seconds, look.ringHex)
	if style == "Meteor" then
		meteor(position, seconds)
		burst(position, radius, "#FFB05A")
		local scar = part(
			"Scorch",
			Vector3.new(0.12, radius, radius),
			CFrame.new(position + Vector3.yAxis * 0.08) * CFrame.Angles(0, 0, math.pi / 2),
			"#3A302C"
		)
		scar.Shape = Enum.PartType.Cylinder
		scar.Material = Enum.Material.Slate
		fade(scar, 25, {})
	else
		task.wait(seconds)
		if style == "Lightning" then
			lightning(position)
		else
			burst(position, radius, "#8A6A48")
		end
	end
	boom(position, look)
end

-- Dust falls first, then the rock.
function Strikes.rockfall(position: Vector3, landsAt: number)
	if distanceTo(position) > SHAKE_STUDS then
		return
	end
	local seconds = math.max(0.05, landsAt - Workspace:GetServerTimeNow())
	local floor = position - Vector3.yAxis * 3.8
	warnAt(floor, 3.6, seconds, "#E0A060")
	local source =
		part("Dust", Vector3.new(6, 0.2, 6), CFrame.new(position + Vector3.yAxis * 3.8), "#B59A78")
	source.Transparency = 1
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromHex("#B59A78"))
	dust.EmissionDirection = Enum.NormalId.Bottom
	dust.Size = NumberSequence.new(0.5, 1.4)
	dust.Transparency = NumberSequence.new(0.4, 1)
	dust.Lifetime = NumberRange.new(0.7, 1)
	dust.Speed = NumberRange.new(5, 8)
	dust.Rate = 35
	dust.Parent = source
	Debris:AddItem(source, seconds + 1)
	task.wait(seconds)
	dust.Enabled = false
	for _ = 1, 4 do
		local offset = Vector3.new(math.random(-20, 20) / 10, 0, math.random(-20, 20) / 10)
		local rock = part(
			"FallingRock",
			Vector3.one * (1 + math.random()),
			CFrame.new(position + offset + Vector3.yAxis * 3),
			"#8C97A3"
		)
		rock.Material = Enum.Material.Slate
		TweenService
			:Create(rock, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.new(floor + offset) * CFrame.Angles(1, 2, 0),
			})
			:Play()
		Debris:AddItem(rock, 0.6)
	end
	boom(position, styles.Crack)
end

-- A machine takes a surge.
function Strikes.spark(position: Vector3)
	if distanceTo(position) > SHAKE_STUDS then
		return
	end
	burst(position, 4, "#BFD0FF")
	Audio.play("Rockfall", 0.4, 1.8)
end

return Strikes
