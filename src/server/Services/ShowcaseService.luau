--!strict
-- Stars for bunkers, and the small models of the best loved ones on the pedestals in the hub. Stars are
-- praise, so there is no way to give a bad rating. Clients read ReplicatedStorage.Showcase, which has
-- Plot_<n> for each place, and Stat_stars on the owner. Rated_<ownerUserId> on a Player is what they gave.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local SocialConfig = require(ReplicatedStorage.Shared.Config.SocialConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local Guard = require(ReplicatedStorage.Shared.Util.Guard)
local Miniature = require(ReplicatedStorage.Shared.Util.Miniature)
local PlayerSchema = require(script.Parent.Parent.Data.PlayerSchema)
local Kit = require(script.Parent.Parent.World.Kit)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local ProgressService = require(script.Parent.ProgressService)
local SessionService = require(script.Parent.SessionService)
local VisitService = require(script.Parent.VisitService)
local WorldService = require(script.Parent.WorldService)

local MOST_BOXES = 160
-- The room above a pedestal.
local WIDTH_STUDS = 5.4
local HEIGHT_STUDS = 5
-- So that a single room does not become a giant one.
local MOST_STUDS_PER_CELL = 1.3
-- Matches the pedestals that SurfaceBuilder makes: across, and how high the top is.
local PLACES = { { x = 0, top = 5.4 }, { x = -11, top = 3.8 }, { x = 11, top = 3.8 } }
local COLORS: { [string]: string } = {
	Floor = "#8C97A3",
	Structure = "#F08A2C",
	Furniture = "#B07A45",
	Storage = "#8A5A34",
	Power = "#F5B82E",
	Air = "#BFE9F5",
	Water = "#4FB9F0",
	Food = "#79C94F",
	Heat = "#E4573D",
}

local ShowcaseService = { Name = "ShowcaseService" }

local published = Instance.new("Configuration")
published.Name = "Showcase"

local station: CFrame
local shown: { { key: string, model: Model? } } = {}
-- By rater and owner, so that a rater whose own save went missing cannot rate again.
local given: { [string]: number } = {}

local function onRate(player: Player, ownerUserId: number, stars: number)
	local owner = Players:GetPlayerByUserId(ownerUserId)
	local data = SessionService.getData(player)
	if not owner or owner == player or not data then
		return
	end
	local known = false
	for _, rating in SocialConfig.ratings do
		known = known or rating.stars == stars
	end
	if not known then
		return
	end
	local function refuse(reason: string)
		NetworkService.notify(player, "Bad", `Can't rate: {reason}`)
	end
	if not VisitService.hasToured(player, owner) then
		return refuse("look around the bunker a little longer first")
	elseif ProgressService.getLevel(player) < SocialConfig.rateMinLevel then
		return refuse(`reach level {SocialConfig.rateMinLevel} first`)
	elseif player:GetAttribute("SaveState") ~= nil then
		return refuse("your game is not being saved right now")
	end

	local key = `{player.UserId}>{ownerUserId}`
	local entry: { owner: number, stars: number }? = nil
	for _, rated in data.rated do
		if rated.owner == ownerUserId then
			entry = rated
		end
	end
	local before = math.max(if entry then entry.stars else 0, given[key] or 0)
	if before == stars then
		return
	end
	given[key] = stars
	if entry then
		entry.stars = stars
	else
		table.insert(data.rated, { owner = ownerUserId, stars = stars })
		if #data.rated > SocialConfig.ratingsKept then
			table.remove(data.rated, 1)
		end
	end
	player:SetAttribute(`Rated_{ownerUserId}`, stars)
	ProgressService.record(owner, "stars", stars - before)
	if before == 0 then
		ProgressService.record(owner, "raters", 1)
		NetworkService.notify(owner, "Good", `{player.DisplayName} gave your bunker {stars} stars!`)
	end
	NetworkService.notify(player, "Good", `You gave {owner.DisplayName}'s bunker {stars} stars`)
end

type Candidate = { owner: Player, plotId: number, stars: number, structures: number }

local function best(): { Candidate }
	local list: { Candidate } = {}
	for _, player in Players:GetPlayers() do
		local data = SessionService.getData(player)
		local plotId = PlotService.getPlotId(player)
		-- Only bunkers that everybody may walk into.
		if
			data
			and plotId
			and data.access.showcase
			and data.access.visits == "Everyone"
			and PlotService.getReport(plotId)
		then
			table.insert(list, {
				owner = player,
				plotId = plotId,
				stars = ProgressService.getStat(player, "stars"),
				structures = PlotService.countStructures(plotId),
			})
		end
	end
	table.sort(list, function(a: Candidate, b: Candidate): boolean
		if a.stars ~= b.stars then
			return a.stars > b.stars
		elseif a.structures ~= b.structures then
			return a.structures > b.structures
		end
		return a.plotId < b.plotId
	end)
	return list
end

local function build(place: number, candidate: Candidate): Model
	local spot = PLACES[place]
	local deepest = PlotService.getDeepestLayer(candidate.plotId)
	local bottom = station * CFrame.new(spot.x, spot.top + 0.3, 2)
	local model = Instance.new("Model")
	model.Name = "Miniature"
	local boxes = Miniature.boxes(function(x: number, y: number, z: number): boolean
		return PlotService.isOpen(candidate.plotId, x, y, z)
	end, deepest, PlotService.getPlacements(candidate.plotId), MOST_BOXES)
	local middleX, middleZ, wide, deep = Miniature.bounds(boxes)
	local scale = math.min(
		WIDTH_STUDS / math.max(wide, deep),
		HEIGHT_STUDS / (deepest + 1),
		MOST_STUDS_PER_CELL
	)
	Kit.disc(model, 3.9, 0.3, station * CFrame.new(spot.x, spot.top, 2), {
		name = "Ground",
		color = WorldConfig.palette.darkMetal,
		decoration = true,
	})
	for _, box in boxes do
		Kit.part(
			model,
			Vector3.new(box.w, box.h, box.d) * scale,
			bottom
				* CFrame.new(
					(box.x - middleX) * scale,
					(deepest + 1 - box.y) * scale,
					(box.z - middleZ) * scale
				),
			{ name = box.kind, color = COLORS[box.kind], decoration = true }
		)
	end
	local plate = Kit.part(
		model,
		Vector3.new(6, 1.6, 0.3),
		station * CFrame.new(spot.x, spot.top - 1.6, -2.6),
		{ name = "Plate", color = WorldConfig.palette.darkMetal, decoration = true }
	)
	Kit.label(
		plate,
		`{candidate.owner.DisplayName}\n★ {candidate.stars}`,
		WorldConfig.palette.lamp
	)
	model.Parent = WorldService.getFolder()
	return model
end

function ShowcaseService.refresh()
	local list = best()
	for place = 1, SocialConfig.showcaseCount do
		local candidate = list[place]
		-- Rebuilt only when something about it is different.
		local key = if candidate
			then `{candidate.owner.UserId} {candidate.plotId} {candidate.stars} {candidate.structures} {PlotService.getReport(
				candidate.plotId
			) and (PlotService.getReport(candidate.plotId) :: any).openCells}`
			else ""
		local now = shown[place]
		if not now or now.key ~= key then
			if now and now.model then
				now.model:Destroy()
			end
			shown[place] = { key = key, model = if candidate then build(place, candidate) else nil }
			published:SetAttribute(`Plot_{place}`, if candidate then candidate.plotId else nil)
		end
	end
end

function ShowcaseService.Init()
	for _, site in WorldConfig.stations do
		if site.id == "BunkerShowcase" then
			station = CFrame.new(site.x, 0, site.z) * CFrame.Angles(0, site.facing * math.pi / 2, 0)
		end
	end
	published.Parent = ReplicatedStorage
	NetworkService.bind("RateBunker", onRate)
	SessionService.onOpened(function(player: Player, data: PlayerSchema.PlayerData)
		for _, rated in data.rated do
			-- Only those who are here matter, and the rest would be hundreds of attributes.
			if Players:GetPlayerByUserId(rated.owner) then
				player:SetAttribute(`Rated_{rated.owner}`, rated.stars)
			end
		end
		for _, other in Players:GetPlayers() do
			local theirs = SessionService.getData(other)
			for _, rated in if theirs then theirs.rated else {} do
				if rated.owner == player.UserId then
					other:SetAttribute(`Rated_{player.UserId}`, rated.stars)
				end
			end
		end
	end)
end

function ShowcaseService.Start()
	task.spawn(function()
		while true do
			task.wait(SocialConfig.showcaseSeconds)
			Guard.call("showcase", ShowcaseService.refresh)
		end
	end)
end

return ShowcaseService
