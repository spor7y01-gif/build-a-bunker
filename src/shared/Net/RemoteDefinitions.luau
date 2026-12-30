--!strict
-- Every message a client may send. The server creates remotes from this list only, and each entry
-- must state its rate limit and check its arguments, so neither can be forgotten.

local ContestCatalog = require("../Config/ContestCatalog")
local EconomyConfig = require("../Config/EconomyConfig")
local LeaderboardConfig = require("../Config/LeaderboardConfig")
local LifeSupportConfig = require("../Config/LifeSupportConfig")
local LookCatalog = require("../Config/LookCatalog")
local TradeConfig = require("../Config/TradeConfig")
local SettingsRules = require("../Util/SettingsRules")
local VisitRules = require("../Util/VisitRules")

export type RemoteDefinition = {
	burst: number,
	perSecond: number,
	-- Checks shape only. Whether the player may do the action is the handler's job.
	validate: (...any) -> boolean,
}

-- True when there are exactly `count` arguments and all are whole numbers of a sensible size.
local function integers(count: number, ...: any): boolean
	if select("#", ...) ~= count then
		return false
	end
	for _, value in { ... } do
		if type(value) ~= "number" or value % 1 ~= 0 or math.abs(value) > 1e6 then
			return false
		end
	end
	return true
end

local function isId(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= 40
end

-- An id and nothing else.
local function oneId(...: any): boolean
	return select("#", ...) == 1 and isId((...))
end

local function noArguments(...: any): boolean
	return select("#", ...) == 0
end

-- An id, and how many: a whole number from 1 to the most one trade allows.
local function idAndCount(...: any): boolean
	local id, count = ...
	return select("#", ...) == 2
		and isId(id)
		and integers(1, count)
		and count >= 1
		and count <= EconomyConfig.maxTradeCount
end

-- A whole number of any size, because user ids are longer than what `integers` allows. Test players have
-- negative ones.
local function isUserId(value: any): boolean
	return type(value) == "number" and value % 1 == 0 and math.abs(value) < 2 ^ 53
end

local function userIdAndSwitch(...: any): boolean
	local userId, on = ...
	return select("#", ...) == 2 and isUserId(userId) and type(on) == "boolean"
end

local function oneSwitch(...: any): boolean
	return select("#", ...) == 1 and type((...)) == "boolean"
end

-- Whether an entry with this id is in a list.
local function oneOf(list: { any }): (...any) -> boolean
	return function(...: any): boolean
		for _, entry in list do
			if entry.id == (...) then
				return select("#", ...) == 1
			end
		end
		return false
	end
end

local definitions: { [string]: RemoteDefinition } = {
	-- The client has started its controllers and can receive state.
	ClientReady = {
		burst = 1,
		perSecond = 0.1,
		validate = function(...: any): boolean
			return select("#", ...) == 0
		end,
	},

	-- An owner lets another player build on their plot, or stops them.
	SetBuilder = {
		burst = 5,
		perSecond = 2,
		validate = userIdAndSwitch,
	},

	-- An owner sends another player away, or lets them come back.
	SetBlocked = { burst = 5, perSecond = 2, validate = userIdAndSwitch },

	-- One of the owner's choices about visitors and helpers, and its value.
	SetAccess = {
		burst = 6,
		perSecond = 2,
		validate = function(...: any): boolean
			local name, value = ...
			if select("#", ...) ~= 2 then
				return false
			elseif name == "visits" then
				return VisitRules.isChoice(value)
			end
			return (
				name == "friendsBuild"
				or name == "helpersDig"
				or name == "helpersRemove"
				or name == "showcase"
			) and type(value) == "boolean"
		end,
	},

	-- Plot. Takes the player to its gate.
	VisitBunker = {
		burst = 2,
		perSecond = 0.3,
		validate = function(...: any): boolean
			return integers(1, ...)
		end,
	},

	-- Owner, stars. Praise for a bunker the player has looked around.
	RateBunker = {
		burst = 3,
		perSecond = 0.5,
		validate = function(...: any): boolean
			local userId, stars = ...
			return select("#", ...) == 2 and isUserId(userId) and integers(1, stars)
		end,
	},

	-- Whether to accept what another player asked, by the id of the request.
	AnswerRequest = {
		burst = 4,
		perSecond = 2,
		validate = function(...: any): boolean
			local id, yes = ...
			return select("#", ...) == 2 and isId(id) and type(yes) == "boolean"
		end,
	},

	-- Asks another player to trade.
	RequestTrade = {
		burst = 3,
		perSecond = 0.5,
		validate = function(...: any): boolean
			return select("#", ...) == 1 and isUserId((...))
		end,
	},
	-- Material, how many. Sets one side of the player's trade.
	SetTradeOffer = {
		burst = 12,
		perSecond = 6,
		validate = function(...: any): boolean
			local id, count = ...
			return select("#", ...) == 2
				and isId(id)
				and integers(1, count)
				and count >= 0
				and count <= TradeConfig.mostOfOne
		end,
	},
	-- The version of the offer that the player agrees to.
	AcceptTrade = {
		burst = 4,
		perSecond = 2,
		validate = function(...: any): boolean
			return integers(1, ...)
		end,
	},
	CancelTrade = { burst = 3, perSecond = 1, validate = noArguments },

	-- Blueprint, player.
	ShareBlueprint = {
		burst = 3,
		perSecond = 0.5,
		validate = function(...: any): boolean
			local index, userId = ...
			return select("#", ...) == 2 and integers(1, index) and isUserId(userId)
		end,
	},

	-- Which daily quest to exchange, by its place in the list.
	SwapQuest = {
		burst = 3,
		perSecond = 0.5,
		validate = function(...: any): boolean
			return integers(1, ...)
		end,
	},

	-- Whether disasters hit this player harder and pay more.
	SetHardMode = { burst = 4, perSecond = 1, validate = oneSwitch },
	StartContest = { burst = 3, perSecond = 0.5, validate = oneOf(ContestCatalog.contests) },
	JoinContest = { burst = 3, perSecond = 1, validate = noArguments },
	StartDrill = { burst = 2, perSecond = 0.5, validate = noArguments },

	SkipTutorial = { burst = 2, perSecond = 0.5, validate = noArguments },
	ResumeTutorial = { burst = 2, perSecond = 0.5, validate = noArguments },

	-- A leaderboard, and whether to show friends only.
	RequestBoard = {
		burst = 8,
		perSecond = 1,
		validate = function(...: any): boolean
			local id, friendsOnly = ...
			for _, board in LeaderboardConfig do
				if board.id == id then
					return select("#", ...) == 2 and type(friendsOnly) == "boolean"
				end
			end
			return false
		end,
	},

	-- One swing at a cell: plot, x, y, z. DigService also holds each player to their tool's speed.
	Dig = {
		burst = 6,
		perSecond = 8,
		validate = function(...: any): boolean
			return integers(4, ...)
		end,
	},

	-- Throws away everything carried of one material.
	DiscardMaterial = {
		burst = 6,
		perSecond = 2,
		validate = function(...: any): boolean
			return select("#", ...) == 1 and isId((...))
		end,
	},

	-- Structure, plot, x, y, z, rotation.
	PlaceStructure = {
		burst = 10,
		perSecond = 6,
		validate = function(...: any): boolean
			return isId((...)) and integers(5, select(2, ...))
		end,
	},

	-- Plot, placement, x, y, z, rotation.
	MoveStructure = {
		burst = 6,
		perSecond = 4,
		validate = function(...: any): boolean
			return integers(6, ...)
		end,
	},

	-- Plot, placement.
	SellStructure = {
		burst = 6,
		perSecond = 4,
		validate = function(...: any): boolean
			return integers(2, ...)
		end,
	},

	-- Plot, placement.
	UpgradeStructure = {
		burst = 6,
		perSecond = 4,
		validate = function(...: any): boolean
			return integers(2, ...)
		end,
	},

	-- Plot, placement, paint code.
	PaintStructure = {
		burst = 8,
		perSecond = 4,
		validate = function(...: any): boolean
			return integers(3, ...)
		end,
	},

	-- Plot, placement. Opens or closes it.
	ToggleDoor = {
		burst = 4,
		perSecond = 2,
		validate = function(...: any): boolean
			return integers(2, ...)
		end,
	},

	-- Plot, placement. One swing of a repair tool.
	RepairStructure = {
		burst = 4,
		perSecond = 4,
		validate = function(...: any): boolean
			return integers(2, ...)
		end,
	},

	-- Plot, placement. Switches a machine on or off.
	SwitchMachine = {
		burst = 6,
		perSecond = 4,
		validate = function(...: any): boolean
			return integers(2, ...)
		end,
	},

	-- Supply, helpings, plot. Puts carried materials into the bunker's stores.
	AddSupply = {
		burst = 5,
		perSecond = 3,
		validate = function(...: any): boolean
			local id, helpings, plotId = ...
			return select("#", ...) == 3
				and isId(id)
				and integers(2, helpings, plotId)
				and helpings >= 1
				and helpings <= LifeSupportConfig.mostHelpings
		end,
	},

	-- Pays to mend everything in the player's own bunker.
	RepairAll = { burst = 2, perSecond = 0.5, validate = noArguments },

	-- Mends everything in the player's own bunker with a repair kit they have.
	UseRepairKit = { burst = 2, perSecond = 0.5, validate = noArguments },

	-- Which of the player's bunkers to open.
	OpenBunker = {
		burst = 2,
		perSecond = 0.2,
		validate = function(...: any): boolean
			return integers(1, ...)
		end,
	},

	-- Look, whether to show it.
	SetLook = {
		burst = 6,
		perSecond = 3,
		validate = function(...: any): boolean
			local id, on = ...
			for _, look in LookCatalog do
				if look.id == id then
					return select("#", ...) == 2 and type(on) == "boolean"
				end
			end
			return false
		end,
	},

	-- Each names a place for a blueprint. The room is the one the player stands in.
	SaveBlueprint = {
		burst = 3,
		perSecond = 1,
		validate = function(...: any): boolean
			return integers(1, ...)
		end,
	},
	BuildBlueprint = {
		burst = 2,
		perSecond = 0.5,
		validate = function(...: any): boolean
			return integers(1, ...)
		end,
	},

	-- An offer. Only the pretend shop in Studio listens. Real purchases never come from a message.
	MockPurchase = { burst = 4, perSecond = 1, validate = oneId },

	-- Plot, rubble. Takes away fallen rock.
	ClearRubble = {
		burst = 4,
		perSecond = 3,
		validate = function(...: any): boolean
			return integers(2, ...)
		end,
	},

	-- Material, count. Sells at the price of the place the player stands in.
	SellMaterial = { burst = 6, perSecond = 4, validate = idAndCount },

	-- Sells everything that is only good for selling.
	SellHaul = { burst = 3, perSecond = 1, validate = noArguments },

	-- Material, count.
	BuyMaterial = { burst = 6, perSecond = 4, validate = idAndCount },

	-- Recipe, times.
	Refine = { burst = 6, perSecond = 4, validate = idAndCount },

	-- Each names a tool.
	BuyTool = { burst = 3, perSecond = 1, validate = oneId },
	EquipTool = { burst = 4, perSecond = 2, validate = oneId },
	UpgradeTool = { burst = 4, perSecond = 2, validate = oneId },

	-- Raises the player's bunker to its next tier.
	UpgradeBunker = { burst = 3, perSecond = 1, validate = noArguments },

	ClaimDaily = { burst = 2, perSecond = 0.5, validate = noArguments },

	-- Setting, value. Changes how the game looks, sounds or moves for this player.
	SetSetting = {
		burst = 12,
		perSecond = 5,
		validate = function(...: any): boolean
			local id, value = ...
			return select("#", ...) == 2 and SettingsRules.isValid(id, value)
		end,
	},

	-- Takes back the player's own last building action.
	UndoBuild = {
		burst = 5,
		perSecond = 4,
		validate = function(...: any): boolean
			return select("#", ...) == 0
		end,
	},
}

return definitions
