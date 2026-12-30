--!strict
-- The shape of a player's saved data, and the steps that bring older saves up to date.

export type Bunker = {
	seed: number, -- Decides where ore is. Never send it to a client.
	excavated: string, -- Serialized CellSet.
	layout: string, -- From BunkerLayout. Empty until the bunker is first saved.
	tier: number, -- Position in BunkerTierCatalog.
	wear: string, -- Damage, from WearCodec.
	-- What is stored, and which machines are off. From LifeSupport.
	systems: { charge: number, fuel: number, water: number, food: number, off: string },
}

-- A quest from QuestCatalog that was handed out, and how far it is.
export type Quest = { id: string, progress: number, done: boolean }

export type PlayerData = {
	version: number,
	cash: number,
	-- Everything carried or stored, by material id. WalletService works out where it is.
	backpack: { [string]: number },
	tools: { [string]: number }, -- Owned tools, with their upgrade level.
	equippedTool: string, -- The digging tool in use.
	bunkers: { Bunker },
	activeBunker: number, -- Position in `bunkers` of the one in use.

	xp: number, -- In total. The level is worked out from it.
	stats: { [string]: number },
	tutorialStep: number, -- The step to do next. One past the last when finished.
	achievements: { [string]: boolean },
	-- Structures unlocked so far. They stay unlocked if the requirements change later.
	unlocks: { [string]: boolean },
	daily: { lastDay: number, claims: number }, -- Days since 1970 in UTC.
	-- Only what the player changed, by id from SettingsCatalog.
	settings: { [string]: boolean | number },

	-- Seconds left of each boost, by name from BoostService.
	boosts: { [string]: number },
	repairKits: number,
	-- The look chosen of each kind, or "Off". What a player may choose comes from their passes, and passes
	-- are never saved.
	looks: { [string]: string },
	blueprints: { string }, -- Saved rooms, from Blueprint. An empty one is "".

	-- Who may do what in this player's bunkers. `visits` is an id from SocialConfig.
	access: {
		visits: string,
		friendsBuild: boolean,
		helpersDig: boolean,
		helpersRemove: boolean, -- What they did not place themselves.
		showcase: boolean,
	},
	-- Days and weeks are counted since 1970 in UTC. Bought quests are in `extra` until they are done.
	quests: {
		day: number,
		daily: { Quest },
		week: number,
		weekly: { Quest },
		extra: { Quest },
		swapDay: number, -- When the free swap was last used.
	},
	-- Bunkers this player rated, by their owner's user id, oldest first.
	rated: { { owner: number, stars: number } },
	tutorialSkippedAt: number, -- The step they left off at, or 0.

	-- Receipts already granted, newest last, so a repeated receipt is never granted twice.
	purchaseIds: { string },
}

type Migration = (data: any) -> ()

-- migrations[n] turns version n into version n + 1, in place. Never edit one that has shipped.
local migrations: { Migration } = {
	-- 1 to 2: structures became a compact string. Nothing could be built in version 1.
	function(data: any)
		for _, bunker in data.bunkers do
			bunker.structures = nil
			bunker.layout = ""
		end
	end,
	-- 2 to 3: tool upgrades, bunker tiers and progression.
	function(data: any)
		data.tools = {}
		for _, toolId in data.ownedTools do
			data.tools[toolId] = 1
		end
		data.ownedTools = nil
		for _, bunker in data.bunkers do
			bunker.tier = 1
		end
		data.xp = 0
		data.stats = {}
		data.tutorialStep = 1
		data.achievements = {}
		data.unlocks = {}
		data.cosmetics = {}
		data.daily = { lastDay = 0, claims = 0 }
	end,
	-- 3 to 4: disasters damage structures, and damage is saved.
	function(data: any)
		for _, bunker in data.bunkers do
			bunker.wear = ""
		end
	end,
	-- 4 to 5: stored power, fuel, water and food. The amounts are what a new bunker had at the time.
	function(data: any)
		for _, bunker in data.bunkers do
			bunker.systems = { charge = 0, fuel = 0, water = 10, food = 10, off = "" }
		end
	end,
	-- 5 to 6: the player's settings.
	function(data: any)
		data.settings = {}
	end,
	-- 6 to 7: a second bunker, and what purchases give. Cosmetics come from passes, which are not saved.
	function(data: any)
		data.activeBunker = 1
		data.boosts = {}
		data.repairKits = 0
		data.looks = {}
		data.blueprints = {}
		data.cosmetics = nil
	end,
	-- 7 to 8: visitors, quests, ratings, and two new tutorial steps in the fifth and sixth place.
	function(data: any)
		data.access = {
			visits = "Everyone",
			friendsBuild = false,
			helpersDig = true,
			helpersRemove = false,
			showcase = true,
		}
		data.quests = { day = 0, daily = {}, week = 0, weekly = {}, extra = {}, swapDay = 0 }
		data.rated = {}
		data.tutorialSkippedAt = 0
		-- Whoever was past a step stays past it, so that no reward comes twice.
		local step = data.tutorialStep or 1
		data.tutorialStep = if step > 6 then 10 elseif step == 6 then 8 else step
		-- Disasters they came through before these were counted.
		local stats = data.stats or {}
		data.stats = stats
		for stat, count in table.clone(stats) do
			local id = string.match(stat, "^survived_(%w+)$")
			if id and count > 0 then
				stats[`seen_{id}`] = 1
				stats.disastersSeen = (stats.disastersSeen or 0) + 1
			end
		end
	end,
}

local PlayerSchema = {}

PlayerSchema.CURRENT_VERSION = #migrations + 1

function PlayerSchema.newBunker(seed: number): Bunker
	return {
		seed = seed,
		excavated = "",
		layout = "",
		tier = 1,
		wear = "",
		systems = { charge = 0, fuel = 0, water = 10, food = 10, off = "" },
	}
end

function PlayerSchema.activeBunker(data: PlayerData): Bunker
	return data.bunkers[data.activeBunker] or data.bunkers[1]
end

-- The backpack and storage follow the best bunker, so opening a new one takes nothing away.
function PlayerSchema.bestTier(data: PlayerData): number
	local best = 1
	for _, bunker in data.bunkers do
		best = math.max(best, bunker.tier)
	end
	return best
end

function PlayerSchema.newPlayer(
	startingCash: number,
	startingToolId: string,
	seed: number
): PlayerData
	return {
		version = PlayerSchema.CURRENT_VERSION,
		cash = startingCash,
		backpack = {},
		tools = { [startingToolId] = 1 },
		equippedTool = startingToolId,
		bunkers = { PlayerSchema.newBunker(seed) },
		activeBunker = 1,
		xp = 0,
		stats = {},
		tutorialStep = 1,
		achievements = {},
		unlocks = {},
		daily = { lastDay = 0, claims = 0 },
		settings = {},
		boosts = {},
		repairKits = 0,
		looks = {},
		blueprints = {},
		access = {
			visits = "Everyone",
			friendsBuild = false,
			helpersDig = true,
			helpersRemove = false,
			showcase = true,
		},
		quests = { day = 0, daily = {}, week = 0, weekly = {}, extra = {}, swapDay = 0 },
		rated = {},
		tutorialSkippedAt = 0,
		purchaseIds = {},
	}
end

-- Upgrades `data` in place. On failure the caller must not save, or it would overwrite data that
-- this server does not understand, such as a save from a newer server during a rolling update.
-- `steps` exists so tests can exercise the logic before the first real migration.
function PlayerSchema.migrate(data: any, steps: { Migration }?): (boolean, string?)
	local pending = steps or migrations
	local target = #pending + 1

	if type(data) ~= "table" or type(data.version) ~= "number" then
		return false, "saved data has no version"
	end
	if data.version % 1 ~= 0 or data.version < 1 then
		return false, `saved data has an invalid version ({data.version})`
	end
	if data.version > target then
		return false, `saved data is version {data.version}, but this server supports {target}`
	end

	while data.version < target do
		local from = data.version
		local ok, message = pcall(pending[from], data)
		if not ok then
			return false, `saved data could not be upgraded from version {from}: {message}`
		end
		data.version = from + 1
	end
	return true, nil
end

return PlayerSchema
