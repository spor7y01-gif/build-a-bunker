--!strict
-- Saving a room and building it again, for players whose pass includes it. Building goes through
-- BuildService piece by piece, so a blueprint follows every rule and costs exactly what its pieces cost.
-- Clients see how many pieces are in each one as Blueprint_<n> on their Player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildCost = require(ReplicatedStorage.Shared.Util.BuildCost)
local PaintCatalog = require(ReplicatedStorage.Shared.Config.PaintCatalog)
local Blueprint = require(ReplicatedStorage.Shared.Util.Blueprint)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local BuildService = require(script.Parent.BuildService)
local EntitlementService = require(script.Parent.EntitlementService)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local RequestService = require(script.Parent.RequestService)
local SessionService = require(script.Parent.SessionService)
local WalletService = require(script.Parent.WalletService)

type Placement = BunkerLayout.Placement

local BlueprintService = { Name = "BlueprintService" }

local function refuse(player: Player, reason: string)
	NetworkService.notify(player, "Bad", `Can't do that: {reason}`)
end

local function publish(player: Player, data: PlayerSchema.PlayerData)
	for index, text in data.blueprints do
		player:SetAttribute(`Blueprint_{index}`, if text ~= "" then Blueprint.count(text) else nil)
	end
end

-- The data, plot and cell of a player who may use this blueprint and stands where they may build.
local function enter(player: Player, index: number): (PlayerSchema.PlayerData?, number, Vector3)
	local data = SessionService.getData(player)
	if not data then
		return nil, 0, Vector3.zero
	end
	if index < 1 or index > EntitlementService.get(player).blueprints then
		refuse(player, "blueprints come with the Bunker Architect pass")
		return nil, 0, Vector3.zero
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local plotId: number?, cell: Vector3?
	if character and humanoid and humanoid.Health > 0 then
		plotId, cell = PlotService.locate(character:GetPivot().Position)
	end
	if not plotId or not cell then
		refuse(player, "stand in the middle of the room first")
		return nil, 0, Vector3.zero
	end
	if not PlotService.canBuild(player, plotId) then
		refuse(player, "you may not build here")
		return nil, 0, Vector3.zero
	end
	return data, plotId, cell :: Vector3
end

local function onSave(player: Player, index: number)
	local data, plotId, cell = enter(player, index)
	if not data then
		return
	end
	local text, count = Blueprint.capture(PlotService.getPlacements(plotId), cell.X, cell.Y, cell.Z)
	if not text then
		return refuse(player, "there is nothing in this room to save")
	end
	while #data.blueprints < index do
		table.insert(data.blueprints, "")
	end
	data.blueprints[index] = text
	publish(player, data)
	NetworkService.notify(player, "Good", `Blueprint {index} saved with {count} pieces`)
end

local function mayPaint(player: Player, code: number): boolean
	for _, paint in PaintCatalog do
		if paint.code == code then
			return not paint.isExtra or EntitlementService.get(player).paints
		end
	end
	return false
end

local function onBuild(player: Player, index: number)
	local data, plotId, cell = enter(player, index)
	if not data then
		return
	end
	local text = data.blueprints[index]
	local pieces = if text and text ~= "" then Blueprint.at(text, cell.X, cell.Y, cell.Z) else nil
	if not pieces then
		return refuse(player, "this blueprint is empty")
	end

	local built: { { placement: Placement, cost: BuildCost.Cost } } = {}
	local problem: string? = nil
	local waiting = pieces
	local progress = true
	-- A lamp may hang on a wall that comes later in the list, so keep going while any piece fits.
	while progress and #waiting > 0 do
		progress = false
		local later: { Blueprint.Piece } = {}
		for _, piece in waiting do
			local placement, reason, cost = BuildService.build(
				player,
				piece.structureId,
				plotId,
				piece.x,
				piece.y,
				piece.z,
				piece.rotation,
				if mayPaint(player, piece.paint) then piece.paint else 0
			)
			if placement then
				table.insert(built, { placement = placement, cost = cost })
				progress = true
			else
				problem = reason
				table.insert(later, piece)
			end
		end
		waiting = later
	end

	if #built == 0 then
		return refuse(player, problem or "nothing fits here")
	end
	BuildService.remember(player, plotId, function(): string?
		-- Backwards, so that nothing is taken away from under something else.
		local left = 0
		for i = #built, 1, -1 do
			local entry = built[i]
			if
				BuildService.unchanged(plotId, entry.placement)
				and PlotService.removeStructure(player, plotId, entry.placement.id)
			then
				WalletService.grant(player, entry.cost)
			else
				left += 1
			end
		end
		return if left > 0 then `{left} pieces have changed since and stay` else nil
	end)
	NetworkService.notify(
		player,
		if #waiting == 0 then "Good" else "Bad",
		if #waiting == 0
			then `Built {#built} pieces`
			else `Built {#built} of {#pieces} pieces. The rest: {problem}`
	)
end

-- The first place for a blueprint that this player has and does not use.
local function freePlace(player: Player): number?
	local data = SessionService.getData(player)
	for index = 1, if data then EntitlementService.get(player).blueprints else 0 do
		local text = (data :: PlayerSchema.PlayerData).blueprints[index]
		if not text or text == "" then
			return index
		end
	end
	return nil
end

-- Offers a copy to another player whose pass includes blueprints. It holds no prices and no ownership, only
-- what stands where, so whoever builds from it still needs every unlock and pays for every piece.
local function onShare(player: Player, index: number, userId: number)
	local data = SessionService.getData(player)
	local other = Players:GetPlayerByUserId(userId)
	local text = if data then data.blueprints[index] else nil
	if not other or other == player or not text or text == "" then
		return
	end
	if index > EntitlementService.get(player).blueprints then
		return refuse(player, "blueprints come with the Bunker Architect pass")
	end
	if not freePlace(other) then
		return refuse(player, `{other.DisplayName} has no free place for a blueprint`)
	end
	local count = Blueprint.count(text)
	RequestService.ask(player, other, "Blueprint", `{count} pieces`, function()
		local place = freePlace(other)
		local theirs = SessionService.getData(other)
		if not place or not theirs then
			return refuse(other, "you have no free place for a blueprint")
		end
		while #theirs.blueprints < place do
			table.insert(theirs.blueprints, "")
		end
		theirs.blueprints[place] = text
		publish(other, theirs)
		NetworkService.notify(other, "Good", `Saved as blueprint {place}`)
		NetworkService.notify(player, "Good", `{other.DisplayName} took your blueprint`)
	end)
end

function BlueprintService.Init()
	NetworkService.bind("ShareBlueprint", onShare)
	SessionService.onOpened(publish)
	NetworkService.bind("SaveBlueprint", onSave)
	NetworkService.bind("BuildBlueprint", onBuild)
end

return BlueprintService
