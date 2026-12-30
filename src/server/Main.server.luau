--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lifecycle = require(ReplicatedStorage.Shared.Util.Lifecycle)
local NetworkService = require(script.Parent.Services.NetworkService)
local SessionService = require(script.Parent.Services.SessionService)

Lifecycle.run({ NetworkService, SessionService })
print("[Server] Build a Bunker started")
