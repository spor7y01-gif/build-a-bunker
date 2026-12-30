--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lifecycle = require(ReplicatedStorage.Shared.Util.Lifecycle)
local NetworkService = require(script.Parent.Services.NetworkService)
local SessionService = require(script.Parent.Services.SessionService)
local ToolUseService = require(script.Parent.Services.ToolUseService)

Lifecycle.run({ NetworkService, SessionService, ToolUseService })
print("[Server] Build a Bunker started")
