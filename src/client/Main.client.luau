--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lifecycle = require(Shared.Util.Lifecycle)
local DeviceController = require(script.Parent.Controllers.DeviceController)
local NetworkController = require(script.Parent.Controllers.NetworkController)

Lifecycle.run({ NetworkController, DeviceController })
NetworkController.send("ClientReady")
