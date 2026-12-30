--!strict
-- Who may visit and who may build. Owners choose, this works it out for every pair of players on the
-- server, and PlotService holds the result. It also takes players to a bunker, sends out those who may not
-- be there, and notices who has had a proper look around.
--
-- Clients see the owner's choices as Access_<name> attributes on their own Player, and on every plot's
-- state Visits, Builder_<userId> and Named_<userId> for those the owner picked by hand. Toured_<userId> on a
-- Player means that they have looked around the bunker of that owner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SocialConfig = require(ReplicatedStorage.Shared.Config.SocialConfig)
local Guard = require(ReplicatedStorage.Shared.Util.Guard)
local VisitRules = require(ReplicatedStorage.Shared.Util.VisitRules)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local DisasterState = require(script.Parent.Parent.Disasters.DisasterState)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local ProgressService = require(script.Parent.ProgressService)
local SessionService = require(script.Parent.SessionService)

local STREAM_SECONDS = 5
local ARRIVE_STUDS = 4

local VisitService = { Name = "VisitService" }

type Book = { [Player]: { [number]: boolean } }

local named: Book = {} -- By owner: whom they let build, for as long as both are here.
local blocked: Book = {} -- By owner: whom they sent away.
local friends: Book = {} -- Both ways round.
local inside: { [Player]: number? } = {} -- The plot somebody is under with permission.
local dwelt: { [Player]: { [number]: number } } = {} -- Seconds, by owner.
local traveling: { [Player]: boolean } = {}
-- By visitor and owner. It outlives a visit to the server, so that coming back does not count again.
local counted: { [string]: boolean } = {}

local function has(book: Book, one: Player, userId: number): boolean
	local list = book[one]
	return list ~= nil and list[userId] == true
end

local function set(book: Book, one: Player, userId: number, value: boolean)
	local list = book[one] or {}
	book[one] = list
	list[userId] = value
end

local function accessOf(owner: Player): any
	local data = SessionService.getData(owner)
	return if data then data.access else nil
end

function VisitService.areFriends(one: Player, other: Player): boolean
	return has(friends, one, other.UserId)
end

function VisitService.isBlocked(owner: Player, other: Player): boolean
	return has(blocked, owner, other.UserId)
end

local function situation(owner: Player, other: Player): VisitRules.Situation
	local access = accessOf(owner)
	return {
		visits = if access then access.visits else "Everyone",
		friendsBuild = access ~= nil and access.friendsBuild,
		isOwner = owner == other,
		isFriend = VisitService.areFriends(owner, other),
		isBuilder = has(named, owner, other.UserId),
		isBlocked = has(blocked, owner, other.UserId),
	}
end

function VisitService.mayVisit(visitor: Player, plotId: number): boolean
	local owner = PlotService.getOwner(plotId)
	return owner == nil or VisitRules.mayVisit(situation(owner, visitor))
end

-- Brings PlotService up to date with everything the owner chose. Also run now and then, because the
-- owner may have opened another bunker, which starts without helpers.
local function apply(owner: Player)
	local access = accessOf(owner)
	local plotId = PlotService.getPlotId(owner)
	if not access or not plotId then
		return
	end
	PlotService.setHelperRules(owner, { dig = access.helpersDig, remove = access.helpersRemove })
	for _, other in Players:GetPlayers() do
		if other ~= owner then
			PlotService.setBuilder(
				owner,
				other.UserId,
				VisitRules.mayBuild(situation(owner, other))
			)
		end
	end
	local state = PlotService.getState(plotId)
	if state then
		state:SetAttribute("Visits", access.visits)
		for _, other in Players:GetPlayers() do
			for name, list in { Named = named, Blocked = blocked } :: { [string]: Book } do
				local on = has(list, owner, other.UserId)
				state:SetAttribute(`{name}_{other.UserId}`, if on then true else nil)
			end
		end
	end
end

local function publish(player: Player, data: PlayerSchema.PlayerData)
	for name, value in data.access :: any do
		player:SetAttribute(`Access_{name}`, value)
	end
end

-- Roblox answers slowly, so friendships are asked for once and remembered. Yields.
local function learnFriends(player: Player)
	for _, other in Players:GetPlayers() do
		if other ~= player and player.Parent then
			local ok, isFriend = pcall(player.IsFriendsWithAsync, player, other.UserId)
			-- An answer that failed counts as no, which only ever allows less.
			if ok and player.Parent and other.Parent then
				set(friends, player, other.UserId, isFriend)
				set(friends, other, player.UserId, isFriend)
				apply(other)
			end
		end
	end
	apply(player)
end

local function sendOut(player: Player, plotId: number)
	local character = player.Character
	if character and character.PrimaryPart then
		local gate = PlotService.getGate(plotId)
		character:PivotTo(gate * CFrame.new(0, ARRIVE_STUDS, 0))
	end
end

local function livingPosition(player: Player): Vector3?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health > 0 then
		return character:GetPivot().Position
	end
	return nil
end

-- Counts a look around somebody else's bunker, once it was long enough to mean something.
local function dwell(visitor: Player, owner: Player, seconds: number)
	local list = dwelt[visitor] or {}
	dwelt[visitor] = list
	local before = list[owner.UserId] or 0
	list[owner.UserId] = before + seconds
	if
		before < SocialConfig.rateAfterSeconds
		and before + seconds >= SocialConfig.rateAfterSeconds
	then
		visitor:SetAttribute(`Toured_{owner.UserId}`, true)
		local key = `{visitor.UserId}>{owner.UserId}`
		if not counted[key] then
			counted[key] = true
			ProgressService.record(visitor, "bunkersVisited", 1)
		end
	end
end

local function guard(seconds: number)
	for _, player in Players:GetPlayers() do
		local position = livingPosition(player)
		local plotId: number?, cell: Vector3? = nil, nil
		if position then
			plotId, cell = PlotService.locate(position)
		end
		local owner = if plotId and cell then PlotService.getOwner(plotId) else nil
		if not plotId or not owner or owner == player then
			inside[player] = nil
			continue
		end
		if VisitService.mayVisit(player, plotId) then
			inside[player] = plotId
			dwell(player, owner, seconds)
		elseif inside[player] ~= plotId or DisasterState.phase() ~= "Active" then
			-- Nobody who was welcome is thrown out into a disaster. They leave when it is over.
			inside[player] = nil
			sendOut(player, plotId)
			NetworkService.notify(player, "Bad", `{owner.DisplayName}'s bunker is private`)
		end
	end
end

-- Whether the visitor has looked around this owner's bunker.
function VisitService.hasToured(visitor: Player, owner: Player): boolean
	return visitor:GetAttribute(`Toured_{owner.UserId}`) == true
end

local function onVisit(player: Player, plotId: number)
	local owner = PlotService.getOwner(plotId)
	if not owner or traveling[player] or not livingPosition(player) then
		return
	end
	local function refuse(reason: string)
		NetworkService.notify(player, "Bad", `Can't visit: {reason}`)
	end
	if DisasterState.phase() == "Active" then
		return refuse("wait until the disaster is over")
	elseif not VisitService.mayVisit(player, plotId) then
		return refuse(`{owner.DisplayName}'s bunker is private`)
	end
	traveling[player] = true
	pcall(function()
		player:RequestStreamAroundAsync(PlotService.getGate(plotId).Position, STREAM_SECONDS)
	end)
	traveling[player] = nil
	-- Everything may have changed meanwhile.
	if
		player.Parent
		and PlotService.getOwner(plotId) == owner
		and VisitService.mayVisit(player, plotId)
		and livingPosition(player)
		and DisasterState.phase() ~= "Active"
	then
		sendOut(player, plotId)
	end
end

local function onSetAccess(player: Player, name: string, value: any)
	local data = SessionService.getData(player)
	if data then
		(data.access :: any)[name] = value
		publish(player, data)
		apply(player)
	end
end

local function other(player: Player, userId: number): Player?
	local found = Players:GetPlayerByUserId(userId)
	return if found ~= player then found else nil
end

function VisitService.Init()
	SessionService.onOpened(publish)
	-- RemoteDefinitions has checked the name and the kind of value.
	NetworkService.bind("SetAccess", onSetAccess)
	NetworkService.bind("VisitBunker", onVisit)
	NetworkService.bind("SetBuilder", function(player: Player, userId: number, allowed: boolean)
		if other(player, userId) then
			set(named, player, userId, allowed)
			if allowed then
				set(blocked, player, userId, false)
			end
			apply(player)
		end
	end)
	NetworkService.bind("SetBlocked", function(player: Player, userId: number, on: boolean)
		if other(player, userId) then
			set(blocked, player, userId, on)
			if on then
				set(named, player, userId, false)
			end
			apply(player)
		end
	end)
end

function VisitService.Start()
	Players.PlayerAdded:Connect(learnFriends)
	for _, player in Players:GetPlayers() do
		task.spawn(learnFriends, player)
	end
	-- Permission does not outlast a visit, so an owner never has a helper they cannot see listed.
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, book in { named, blocked, friends } do
			book[player] = nil
			for _, list in book do
				list[player.UserId] = nil
			end
		end
		inside[player] = nil
		dwelt[player] = nil
		traveling[player] = nil
		for _, owner in Players:GetPlayers() do
			owner:SetAttribute(`Toured_{player.UserId}`, nil)
			if dwelt[owner] then
				dwelt[owner][player.UserId] = nil
			end
		end
	end)

	task.spawn(function()
		while true do
			local waited = task.wait(SocialConfig.guardSeconds)
			for _, player in Players:GetPlayers() do
				Guard.call("apply visiting rules", apply, player)
			end
			Guard.call("watch visitors", guard, waited)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(SocialConfig.friendCheckSeconds)
			for _, player in Players:GetPlayers() do
				Guard.call("ask for friends", learnFriends, player)
			end
		end
	end)
end

return VisitService
