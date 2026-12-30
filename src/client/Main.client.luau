--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lifecycle = require(Shared.Util.Lifecycle)
local BuildController = require(script.Parent.Controllers.BuildController)
local DeviceController = require(script.Parent.Controllers.DeviceController)
local DigController = require(script.Parent.Controllers.DigController)
local HudController = require(script.Parent.Controllers.HudController)
local MachineController = require(script.Parent.Controllers.MachineController)
local NetworkController = require(script.Parent.Controllers.NetworkController)
local PlotController = require(script.Parent.Controllers.PlotController)
local ToolAnimationController = require(script.Parent.Controllers.ToolAnimationController)

Lifecycle.run({
	NetworkController,
	DeviceController,
	HudController,
	PlotController,
	ToolAnimationController,
	DigController,
	BuildController,
	MachineController,
})
NetworkController.send("ClientReady")
