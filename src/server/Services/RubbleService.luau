--!strict
-- Rock that fell into bunkers. It lies in a cell until somebody clears it, blocks building there, and is
-- never saved.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetCatalog = require(ReplicatedStorage.Shared.Config.AssetCatalog)
local DisasterConfig = require(ReplicatedStorage.Shared.Config.DisasterConfig)
local AssetLibrary = require(ReplicatedStorage.Shared.Util.AssetLibrary)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local NetworkService = require(script.Parent.NetworkService)
local PlotService = require(script.Parent.PlotService)
local WalletService = require(script.Parent.WalletService)

type Rubble = { id: number, plotId: number, x: number, y: number, z: number, model: Model }

local REACH_MARGIN_STUDS = 4

local RubbleService = { Name = "RubbleService" }

local piles: { Rubble } = {}
local lastId = 0

local function prune()
	for i = #piles, 1, -1 do
		-- A plot that was released took its rubble with it.
		if not piles[i].model.Parent then
			table.remove(piles, i)
		end
	end
end

function RubbleService.isAt(plotId: number, x: number, y: number, z: number): boolean
	prune()
	for _, pile in piles do
		if pile.plotId == plotId and pile.x == x and pile.y == y and pile.z == z then
			return true
		end
	end
	return false
end

function RubbleService.count(plotId: number): number
	prune()
	local count = 0
	for _, pile in piles do
		count += if pile.plotId == plotId then 1 else 0
	end
	return count
end

-- Leaves rubble on the floor under a cell, unless something stands there or the plot has enough of it.
function RubbleService.drop(plotId: number, x: number, y: number, z: number)
	local contents = PlotService.getContents(plotId)
	if not contents or RubbleService.count(plotId) >= DisasterConfig.maxRubblePerPlot then
		return
	end
	while PlotService.isOpen(plotId, x, y + 1, z) do
		y += 1
	end
	if RubbleService.isAt(plotId, x, y, z) or PlotService.isBodyTaken(plotId, x, y, z) then
		return
	end
	lastId += 1
	local model = AssetLibrary.clone(AssetCatalog.rubble) :: Model
	model.Name = "Rubble"
	model:SetAttribute("RubbleId", lastId)
	model:SetAttribute("PlotId", plotId)
	model:PivotTo(
		PlotSpace.cellFrame(plotId, x, y, z)
			* CFrame.new(0, -PlotSpace.HALF_CELL_STUDS, 0)
			* CFrame.Angles(0, math.random(0, 3) * math.pi / 2, 0)
	)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			-- Nobody can be shut in or stuck.
			part.CanCollide = false
		end
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RubblePrompt"
	prompt.ObjectText = "Rubble"
	prompt.ActionText = "Clear"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = model.PrimaryPart
	model.Parent = contents
	table.insert(piles, { id = lastId, plotId = plotId, x = x, y = y, z = z, model = model })
end

-- Anyone may help. Whoever may build there keeps the rock.
local function onClear(player: Player, plotId: number, rubbleId: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	prune()
	for index, pile in piles do
		if pile.id == rubbleId and pile.plotId == plotId then
			local distance = (character:GetPivot().Position - pile.model:GetPivot().Position).Magnitude
			if distance > DisasterConfig.rubbleReachStuds + REACH_MARGIN_STUDS then
				return
			end
			table.remove(piles, index)
			pile.model:Destroy()
			if PlotService.canBuild(player, plotId) then
				WalletService.collect(player, DisasterConfig.rubbleMaterialId)
			end
			return
		end
	end
end

function RubbleService.Init()
	NetworkService.bind("ClearRubble", onClear)
end

return RubbleService
