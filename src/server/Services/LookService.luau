--!strict
-- Which of their looks a player shows. Clients see Look_<kind> attributes on every Player and draw them.
-- ToolService puts tool skins on.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LookCatalog = require(ReplicatedStorage.Shared.Config.LookCatalog)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local EntitlementService = require(script.Parent.EntitlementService)
local NetworkService = require(script.Parent.NetworkService)

local KINDS: { LookCatalog.Kind } = { "NameTag", "Hat", "ToolSkin", "Companion" }

local LookService = { Name = "LookService" }

local open: { [Player]: PlayerSchema.PlayerData } = {}
local listeners: { (player: Player, kind: LookCatalog.Kind) -> () } = {}

-- The id of the look the player shows of this kind.
function LookService.active(player: Player, kind: LookCatalog.Kind): string?
	local data = open[player]
	return if data
		then StoreRules.activeLook(kind, EntitlementService.get(player).looks, data.looks[kind])
		else nil
end

function LookService.onChanged(listener: (player: Player, kind: LookCatalog.Kind) -> ())
	table.insert(listeners, listener)
end

local function publish(player: Player)
	if not open[player] then
		return
	end
	for _, kind in KINDS do
		local id = LookService.active(player, kind)
		if player:GetAttribute(`Look_{kind}`) ~= id then
			-- Before the attribute, so that a new tool is there when the client takes it in hand.
			for _, listener in listeners do
				listener(player, kind)
			end
			player:SetAttribute(`Look_{kind}`, id)
		end
	end
end

-- SessionService calls these when the player's data arrives and before it goes.
function LookService.open(player: Player, data: PlayerSchema.PlayerData)
	open[player] = data
	publish(player)
end

function LookService.close(player: Player)
	open[player] = nil
end

function LookService.Init()
	EntitlementService.onChanged(publish)
	-- A look's id and whether to show it. RemoteDefinitions has checked that the look exists.
	NetworkService.bind("SetLook", function(player: Player, lookId: string, on: boolean)
		local data = open[player]
		for _, look in LookCatalog do
			if data and look.id == lookId and EntitlementService.get(player).looks[lookId] then
				data.looks[look.kind] = if on then lookId else StoreRules.OFF
				publish(player)
			end
		end
	end)
end

return LookService
