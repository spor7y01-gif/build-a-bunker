--!strict
-- What the menu's pages ask about the player: what they have, what they can pay and where they stand. It
-- all comes from attributes the server sets, and only decides what is shown. The server checks again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local WorldConfig = require(Shared.Config.WorldConfig)
local BuildCost = require(Shared.Util.BuildCost)
local PlotSpace = require(Shared.Util.PlotSpace)
local Progression = require(Shared.Util.Progression)

local SECONDS_PER_DAY = 86400

local localPlayer = Players.LocalPlayer

local PlayerState = {}

function PlayerState.numberOf(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

function PlayerState.number(name: string): number
	return PlayerState.numberOf(localPlayer, name)
end

function PlayerState.carried(materialId: string): number
	return PlayerState.number(`Material_{materialId}`)
end

function PlayerState.level(): number
	return (Progression.levelFor(PlayerState.number("Xp")))
end

function PlayerState.canPay(cost: BuildCost.Cost): boolean
	if PlayerState.number("Cash") < cost.cash then
		return false
	end
	for id, count in cost.materials do
		if PlayerState.carried(id) < count then
			return false
		end
	end
	return true
end

function PlayerState.position(): Vector3?
	local character = localPlayer.Character
	return if character then character:GetPivot().Position else nil
end

function PlayerState.isAt(stationId: string): boolean
	local at = PlayerState.position()
	for _, station in WorldConfig.stations do
		if at and station.id == stationId and station.isOpen then
			local offset = Vector3.new(at.X - station.x, 0, at.Z - station.z)
			return offset.Magnitude <= EconomyConfig.stationReachStuds
		end
	end
	return false
end

function PlayerState.atSellBox(): boolean
	local at = PlayerState.position()
	local plotId = if at then PlotSpace.locate(at) else nil
	local states = ReplicatedStorage:FindFirstChild("PlotStates")
	local state = if states and plotId then states:FindFirstChild(tostring(plotId)) else nil
	if not at or not plotId or not state then
		return false
	end
	local cell = WorldConfig.sellBoxCell
	local box = PlotSpace.cellFrame(plotId, cell.x, cell.y, cell.z).Position
	return state:GetAttribute("OwnerUserId") == localPlayer.UserId
		and (at - box).Magnitude <= EconomyConfig.sellBoxReachStuds
end

-- The share of the full price where the player stands, or nil when they cannot sell there.
function PlayerState.sellRate(): number?
	if PlayerState.isAt("ResourceExchange") then
		return EconomyConfig.exchangeRate
	end
	return if PlayerState.atSellBox() then EconomyConfig.sellBoxRate else nil
end

function PlayerState.dailyIsReady(): boolean
	-- The day is 0 for someone who never claimed, and nil until their data has arrived.
	local day = localPlayer:GetAttribute("DailyDay")
	return type(day) == "number" and day < os.time() // SECONDS_PER_DAY
end

function PlayerState.plural(count: number, word: string): string
	return if count == 1 then `1 {word}` else `{count} {word}s`
end

-- 1234567 as 1,234,567.
function PlayerState.commas(value: number): string
	local text = tostring(math.floor(value))
	local grouped = string.gsub(string.reverse(text), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(grouped), "^,", ""))
end

function PlayerState.rewardText(reward: ProgressionConfig.Reward): string
	local text = Progression.costText({ cash = reward.cash, materials = reward.materials })
	return `{text} and {reward.xp} XP`
end

return PlayerState
