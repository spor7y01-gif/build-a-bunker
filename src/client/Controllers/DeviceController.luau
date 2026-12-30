--!strict
-- Reports how the player is controlling the game right now, so prompts and layouts can follow a
-- change of device, such as plugging a gamepad into a PC.

local UserInputService = game:GetService("UserInputService")

export type Device = "KeyboardAndMouse" | "Touch" | "Gamepad"

local DeviceController = { Name = "DeviceController" }

local changed = Instance.new("BindableEvent")
DeviceController.Changed = changed.Event

function DeviceController.current(): Device
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Touch then
		return "Touch"
	elseif preferred == Enum.PreferredInput.Gamepad then
		return "Gamepad"
	end
	return "KeyboardAndMouse"
end

function DeviceController.Start()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		changed:Fire(DeviceController.current())
	end)
end

return DeviceController
