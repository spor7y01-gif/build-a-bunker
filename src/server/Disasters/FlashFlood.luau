--!strict
-- Water runs down the stairs and collects at the bottom of each bunker. Closed doors slow it, pumps
-- take it out, and whoever stays under it drowns. Clients draw it from the WaterY attribute on a
-- bunker's contents, which is the height of its surface in the world.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local DisasterRules = require(ReplicatedStorage.Shared.Util.DisasterRules)
local PlotService = require(script.Parent.Parent.Services.PlotService)
local Context = require(script.Parent.Context)

local cellStuds = GameConfig.cellSizeStuds
-- From the middle of a character to its mouth.
local MOUTH_STUDS = 1.6
-- Water this deep reaches what stands on the floor.
local WET_STUDS = 1

local FlashFlood = {}

local volumes: { [number]: number } = {} -- Cells of water, by plot.
local peaks: { [number]: number } = {}
local owners: { [number]: Player } = {}
local soakDue: (number) -> boolean

local function worldY(plotId: number): number?
	local report = PlotService.getReport(plotId)
	local level = if report
		then DisasterRules.waterLevel(
			report.openPerLayer,
			report.deepestLayer,
			volumes[plotId] or 0
		)
		else nil
	return if level then -WorldConfig.surfaceCapStuds - level * cellStuds else nil
end

local function publish(plotId: number)
	-- The water leaves with the bunker, so that the next owner does not get it.
	if PlotService.getOwner(plotId) ~= owners[plotId] then
		volumes[plotId] = nil
		return
	end
	local contents = PlotService.getContents(plotId)
	if contents then
		contents:SetAttribute("WaterY", worldY(plotId))
	end
end

function FlashFlood.Start(context: Context.Context)
	table.clear(volumes)
	soakDue = Context.timer(context.tuning.soakEverySeconds)
end

function FlashFlood.Step(context: Context.Context, deltaTime: number)
	local tuning = context.tuning
	local soak = soakDue(deltaTime)
	for _, bunker in context.bunkers() do
		owners[bunker.plotId] = bunker.owner
		local report = bunker.report
		local inflow = (tuning.inflowBase + report.openCells * tuning.inflowPerCell)
			* bunker.difficulty
		if report.sealedCells > 0 then
			inflow *= tuning.sealedInflowShare
		end
		volumes[bunker.plotId] = math.clamp(
			(volumes[bunker.plotId] or 0) + (inflow - report.drainage) * deltaTime,
			0,
			report.openCells
		)
		publish(bunker.plotId)

		local surface = worldY(bunker.plotId)
		if soak and surface then
			for _, placement in bunker.placements do
				local structure = BunkerLayout.structure(placement.structureId)
				local _, height = 1, 1
				if structure then
					_, height = BunkerLayout.footprint(structure, placement.rotation)
				end
				local bottom = -WorldConfig.surfaceCapStuds - (placement.y + height) * cellStuds
				if surface > bottom + WET_STUDS then
					context.damage(bunker, placement, tuning.soakDamage)
				end
			end
		end
	end

	for _, survivor in context.survivors() do
		if survivor.shelter == "Surface" then
			if survivor.position.Y < tuning.surfaceSafeHeightStuds then
				context.hurt(survivor, tuning.surfaceDamagePerSecond * deltaTime)
			end
		elseif survivor.plotId and volumes[survivor.plotId] then
			local surface = worldY(survivor.plotId)
			if surface and surface > survivor.position.Y + MOUTH_STUDS then
				context.hurt(survivor, tuning.drownDamagePerSecond * deltaTime)
			end
		end
	end
	peaks = table.clone(volumes)
end

function FlashFlood.Recover(_context: Context.Context, share: number)
	for plotId in table.clone(volumes) do
		volumes[plotId] = (peaks[plotId] or 0) * (1 - share)
		publish(plotId)
	end
end

function FlashFlood.Finish(_context: Context.Context)
	table.clear(volumes)
	table.clear(peaks)
	table.clear(owners)
	for _, site in WorldConfig.plots do
		local contents = PlotService.getContents(site.id)
		if contents then
			contents:SetAttribute("WaterY", nil)
		end
	end
end

return FlashFlood
