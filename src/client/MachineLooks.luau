--!strict
-- Makes machines look and sound like what they are doing: status lights, lamps, the level in tanks, and
-- the hum of whatever runs nearby. The names of the parts are in docs/ASSET_PIPELINE.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MachineStatusCatalog = require(Shared.Config.MachineStatusCatalog)
local BunkerLayout = require(Shared.Util.BunkerLayout)
local BunkerReadings = require(script.Parent.BunkerReadings)
local Audio = require(script.Parent.Effects.Audio)

local HEAR_STUDS = 36
local DARK = Color3.fromHex("#2B3038")

type Look = {
	lights: { BasePart },
	lamps: { [BasePart]: Color3 },
	levels: { [BasePart]: { size: Vector3, offset: CFrame } },
	structure: Model,
}

export type Heard = { [string]: number }

local MachineLooks = {}

local looks: { [Model]: Look } = {}
local loops: { [string]: Audio.Loop } = {}

local function read(structure: Model): Look
	local look: Look = { lights = {}, lamps = {}, levels = {}, structure = structure }
	for _, part in structure:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		if part.Name == "StatusLight" then
			table.insert(look.lights, part)
		elseif part.Name == "Lamp" then
			look.lamps[part] = part.Color
		elseif part.Name == "WaterLevel" then
			look.levels[part] = {
				size = part.Size,
				offset = structure:GetPivot():ToObjectSpace(part.CFrame),
			}
		end
	end
	return look
end

-- Whether a structure is doing its job. Anything without a status has no power to lose.
function MachineLooks.runs(structure: Model): boolean
	local status = MachineStatusCatalog.byId[structure:GetAttribute("Status") :: any]
	if structure:GetAttribute("Broken") then
		return false
	end
	return if status then status.runs else true
end

local function setLamp(part: BasePart, color: Color3, on: boolean)
	local wanted = if on then color else DARK
	if part.Color ~= wanted then
		part.Color = wanted
		part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	local light = part:FindFirstChildWhichIsA("Light")
	if light and light.Enabled ~= on then
		light.Enabled = on
	end
end

-- A tank's level goes down from the top. Cylinders lie along X, so the tall axis is looked up.
local function setLevel(look: Look, share: number)
	for part, whole in look.levels do
		local up = whole.offset:VectorToObjectSpace(Vector3.yAxis)
		local axis = if math.abs(up.X) > 0.9
			then Vector3.xAxis
			elseif math.abs(up.Y) > 0.9 then Vector3.yAxis
			else Vector3.zAxis
		local tall = whole.size:Dot(axis)
		local height = tall * math.clamp(share, 0.04, 1)
		if math.abs(part.Size:Dot(axis) - height) > 0.03 then
			part.Size = whole.size - axis * (tall - height)
			part.CFrame = look.structure:GetPivot()
				* CFrame.new(0, -(tall - height) / 2, 0)
				* whole.offset
		end
	end
end

-- Call for every structure nearby. `blink` changes between calls. Adds to `heard` what can be heard.
function MachineLooks.update(structure: Model, distance: number, blink: boolean, heard: Heard)
	local look = looks[structure]
	if not look then
		look = read(structure)
		looks[structure] = look
	end
	local status = MachineStatusCatalog.byId[structure:GetAttribute("Status") :: any]
	local runs = MachineLooks.runs(structure)
	if status then
		-- A fault also blinks, so it does not take color to notice it.
		local color = Color3.fromHex(status.colorHex)
		for _, light in look.lights do
			light.Color = if status.level == "Fault" and blink then DARK else color
		end
	end
	local contents = BunkerReadings.contents(structure:GetAttribute("PlotId") :: number)
	local dark = contents ~= nil and BunkerReadings.number(contents, "Tripped") > 0
	for part, color in look.lamps do
		-- When the power is cut, ordinary lamps flicker.
		setLamp(part, color, runs and not (dark and (status ~= nil or blink)))
	end
	if contents and next(look.levels) then
		local storage = BunkerReadings.number(contents, "WaterStorage")
		setLevel(
			look,
			if storage > 0 then BunkerReadings.number(contents, "Water") / storage else 0
		)
	end

	local catalog = BunkerLayout.structure(structure:GetAttribute("StructureId") :: string)
	if catalog and catalog.sound and runs and distance < HEAR_STUDS then
		heard[catalog.sound] =
			math.max(heard[catalog.sound] or 0, (1 - distance / HEAR_STUDS) ^ 1.5)
	end
end

-- One loop for each kind of sound, as loud as its nearest machine.
function MachineLooks.playHeard(heard: Heard)
	for name in heard do
		loops[name] = loops[name] or Audio.loop(name)
	end
	for name, loop in loops do
		-- In steps, so that walking about does not keep changing the volume.
		loop.setShare(math.round((heard[name] or 0) * 8) / 8)
	end
end

function MachineLooks.forget(structure: Model)
	looks[structure] = nil
end

return MachineLooks
