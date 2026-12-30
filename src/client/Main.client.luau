--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lifecycle = require(Shared.Util.Lifecycle)
local BuildController = require(script.Parent.Controllers.BuildController)
local DeviceController = require(script.Parent.Controllers.DeviceController)
local DigController = require(script.Parent.Controllers.DigController)
local DisasterController = require(script.Parent.Controllers.DisasterController)
local HudController = require(script.Parent.Controllers.HudController)
local LookController = require(script.Parent.Controllers.LookController)
local MachineController = require(script.Parent.Controllers.MachineController)
local MenuController = require(script.Parent.Controllers.MenuController)
local NetworkController = require(script.Parent.Controllers.NetworkController)
local PlotController = require(script.Parent.Controllers.PlotController)
local RepairController = require(script.Parent.Controllers.RepairController)
local StoreController = require(script.Parent.Controllers.StoreController)
local SystemsController = require(script.Parent.Controllers.SystemsController)
local TitleController = require(script.Parent.Controllers.TitleController)
local ToolAnimationController = require(script.Parent.Controllers.ToolAnimationController)
local TutorialController = require(script.Parent.Controllers.TutorialController)

Lifecycle.run({
	NetworkController,
	DeviceController,
	HudController,
	PlotController,
	ToolAnimationController,
	DigController,
	BuildController,
	RepairController,
	MachineController,
	SystemsController,
	MenuController,
	TutorialController,
	DisasterController,
	LookController,
	StoreController,
	TitleController,
})
NetworkController.send("ClientReady")
