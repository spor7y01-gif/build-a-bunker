--!strict
-- The maths of disasters, free of Roblox so that it can be tested. The server decides with it.

local DisasterCatalog = require("../Config/DisasterCatalog")
local DisasterConfig = require("../Config/DisasterConfig")
local ProgressionConfig = require("../Config/ProgressionConfig")
local SocialConfig = require("../Config/SocialConfig")

type Disaster = DisasterCatalog.Disaster

export type Outcome = {
	survived: boolean,
	sheltered: boolean,
	intact: boolean, -- Nothing in the player's own bunker stopped working.
	together: number?, -- What `togetherShare` came to.
}

local DisasterRules = {}

function DisasterRules.get(id: any): Disaster?
	for _, disaster in DisasterCatalog do
		if disaster.id == id then
			return disaster
		end
	end
	return nil
end

-- Picks the next disaster. `roll` is from 0 up to 1. The last one does not come twice in a row, and
-- the hard ones wait until someone in the server is ready for them.
function DisasterRules.choose(highestLevel: number, lastId: string?, roll: number): Disaster
	local pool: { Disaster } = {}
	local total = 0
	for _, disaster in DisasterCatalog do
		if disaster.minLevel <= highestLevel and disaster.id ~= lastId then
			table.insert(pool, disaster)
			total += disaster.weight
		end
	end
	assert(#pool > 0, "no disaster fits this server")
	local left = roll * total
	for _, disaster in pool do
		left -= disaster.weight
		if left < 0 then
			return disaster
		end
	end
	return pool[#pool]
end

function DisasterRules.difficulty(bunkerTier: number, level: number): number
	local tiers = DisasterConfig.difficultyByTier
	local base = tiers[math.clamp(bunkerTier, 1, #tiers)]
	return math.min(
		DisasterConfig.maxDifficulty,
		base + (level - 1) * DisasterConfig.difficultyPerLevel
	)
end

-- How much of a hit a kind of structure takes.
function DisasterRules.vulnerability(damageKind: string, category: string): number
	return DisasterConfig.vulnerability[damageKind][category] or 0
end

-- What surviving with others adds to the reward, as a share of it.
function DisasterRules.togetherShare(
	companions: number,
	withFriend: boolean,
	everyoneSurvived: boolean
): number
	return math.min(companions, SocialConfig.mostCompanions) * SocialConfig.companionShare
		+ (if companions > 0 and withFriend then SocialConfig.friendShare else 0)
		+ (if everyoneSurvived then SocialConfig.everyoneShare else 0)
end

function DisasterRules.reward(
	disaster: Disaster,
	difficulty: number,
	outcome: Outcome
): ProgressionConfig.Reward
	local share = if outcome.survived then 1 else DisasterConfig.knockedOutShare
	if outcome.survived and outcome.sheltered then
		share += DisasterConfig.shelterBonusShare
	end
	if outcome.survived and outcome.intact then
		share += DisasterConfig.intactBonusShare
	end
	if outcome.survived then
		share += outcome.together or 0
	end
	return {
		cash = math.floor(disaster.reward.cash * difficulty * share),
		xp = math.floor(disaster.reward.xp * difficulty * share),
		materials = if outcome.survived then table.clone(disaster.reward.materials) else {},
	}
end

-- Where the surface of the water is after `volume` cells of it ran to the bottom of a bunker. Counted
-- in layers from the top: 2.25 is a quarter of the way down layer 2. Nil when there is no water.
function DisasterRules.waterLevel(
	openPerLayer: { [number]: number },
	deepestLayer: number,
	volume: number
): number?
	if volume <= 0 then
		return nil
	end
	local left = volume
	for layer = deepestLayer, 0, -1 do
		local room = openPerLayer[layer] or 0
		if left < room then
			return layer + 1 - left / room
		end
		left -= room
	end
	return 0
end

-- How warmth changes in a second. `chill` already counts the shelter and the difficulty.
function DisasterRules.warmthChange(
	tuning: { [string]: number },
	chill: number,
	layer: number,
	heat: number,
	companions: number
): number
	return -chill
		+ layer * tuning.warmthPerLayer
		+ heat
		+ math.min(companions, tuning.mostCompanions) * tuning.warmthPerCompanion
end

return DisasterRules
