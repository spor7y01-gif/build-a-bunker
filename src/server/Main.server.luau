--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lifecycle = require(ReplicatedStorage.Shared.Util.Lifecycle)
local BlueprintService = require(script.Parent.Services.BlueprintService)
local BoostService = require(script.Parent.Services.BoostService)
local BuildService = require(script.Parent.Services.BuildService)
local DigService = require(script.Parent.Services.DigService)
local DisasterService = require(script.Parent.Services.DisasterService)
local EconomyService = require(script.Parent.Services.EconomyService)
local EntitlementService = require(script.Parent.Services.EntitlementService)
local LifeSupportService = require(script.Parent.Services.LifeSupportService)
local LootService = require(script.Parent.Services.LootService)
local LookService = require(script.Parent.Services.LookService)
local NetworkService = require(script.Parent.Services.NetworkService)
local PlotService = require(script.Parent.Services.PlotService)
local ProgressService = require(script.Parent.Services.ProgressService)
local PurchaseService = require(script.Parent.Services.PurchaseService)
local RubbleService = require(script.Parent.Services.RubbleService)
local SessionService = require(script.Parent.Services.SessionService)
local SettingsService = require(script.Parent.Services.SettingsService)
local SpawnService = require(script.Parent.Services.SpawnService)
local ToolService = require(script.Parent.Services.ToolService)
local ToolUseService = require(script.Parent.Services.ToolUseService)
local WalletService = require(script.Parent.Services.WalletService)
local WorldService = require(script.Parent.Services.WorldService)

-- WorldService is first because PlotService builds inside its folder. SessionService is last because
-- it lets players in.
Lifecycle.run({
	WorldService,
	NetworkService,
	SettingsService,
	EntitlementService,
	LookService,
	WalletService,
	BoostService,
	PlotService,
	ProgressService,
	EconomyService,
	ToolService,
	SpawnService,
	DigService,
	BuildService,
	BlueprintService,
	ToolUseService,
	RubbleService,
	LootService,
	LifeSupportService,
	DisasterService,
	PurchaseService,
	SessionService,
})
print("[Server] Build a Bunker started")
