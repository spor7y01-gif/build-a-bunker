--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lifecycle = require(ReplicatedStorage.Shared.Util.Lifecycle)
local BlueprintService = require(script.Parent.Services.BlueprintService)
local BoostService = require(script.Parent.Services.BoostService)
local BuildService = require(script.Parent.Services.BuildService)
local ContestService = require(script.Parent.Services.ContestService)
local DigService = require(script.Parent.Services.DigService)
local DisasterService = require(script.Parent.Services.DisasterService)
local EconomyService = require(script.Parent.Services.EconomyService)
local EligibilityService = require(script.Parent.Services.EligibilityService)
local EntitlementService = require(script.Parent.Services.EntitlementService)
local LeaderboardService = require(script.Parent.Services.LeaderboardService)
local LifeSupportService = require(script.Parent.Services.LifeSupportService)
local LookService = require(script.Parent.Services.LookService)
local LootService = require(script.Parent.Services.LootService)
local NetworkService = require(script.Parent.Services.NetworkService)
local PlotService = require(script.Parent.Services.PlotService)
local ProgressService = require(script.Parent.Services.ProgressService)
local PurchaseService = require(script.Parent.Services.PurchaseService)
local QuestService = require(script.Parent.Services.QuestService)
local RequestService = require(script.Parent.Services.RequestService)
local RescueService = require(script.Parent.Services.RescueService)
local RubbleService = require(script.Parent.Services.RubbleService)
local SessionService = require(script.Parent.Services.SessionService)
local SettingsService = require(script.Parent.Services.SettingsService)
local ShowcaseService = require(script.Parent.Services.ShowcaseService)
local SpawnService = require(script.Parent.Services.SpawnService)
local Telemetry = require(script.Parent.Services.Telemetry)
local ToolService = require(script.Parent.Services.ToolService)
local ToolUseService = require(script.Parent.Services.ToolUseService)
local TradeService = require(script.Parent.Services.TradeService)
local VisitService = require(script.Parent.Services.VisitService)
local WalletService = require(script.Parent.Services.WalletService)
local WorldService = require(script.Parent.Services.WorldService)

-- WorldService is first because PlotService builds inside its folder. SessionService is last because
-- it lets players in.
Lifecycle.run({
	WorldService,
	NetworkService,
	SettingsService,
	EntitlementService,
	EligibilityService,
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
	VisitService,
	RequestService,
	BlueprintService,
	TradeService,
	ToolUseService,
	RubbleService,
	LootService,
	LifeSupportService,
	RescueService,
	DisasterService,
	PurchaseService,
	QuestService,
	ContestService,
	ShowcaseService,
	LeaderboardService,
	Telemetry,
	SessionService,
})
print("[Server] Build a Bunker started")
