--!strict
-- Shakes the camera. Players who turned that off, or asked for less motion, get none of it.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Preferences = require(script.Parent.Parent.Preferences)

local SPEED = 14

local Shake = {}

local strength, endsAt, seconds = 0, 0, 1

-- `amount` is in studs. A weaker shake does not replace a stronger one that is still going.
function Shake.add(amount: number, duration: number)
	local now = os.clock()
	local left = if now < endsAt then strength * (endsAt - now) / seconds else 0
	if amount > left then
		strength, seconds, endsAt = amount, duration, now + duration
	end
end

function Shake.start()
	RunService:BindToRenderStep("DisasterShake", Enum.RenderPriority.Camera.Value + 1, function()
		local now = os.clock()
		if
			now >= endsAt
			or not Preferences.isOn("CameraShake")
			or not Preferences.allowsMotion()
		then
			return
		end
		local amount = strength * (endsAt - now) / seconds
		local function wave(seed: number): number
			return math.noise(now * SPEED, seed) * amount
		end
		local camera = Workspace.CurrentCamera
		camera.CFrame *= CFrame.new(wave(1), wave(2), 0) * CFrame.Angles(0, 0, wave(3) * 0.05)
	end)
end

return Shake
