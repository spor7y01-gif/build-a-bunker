--!strict
-- How players visit, help, rate and trade with each other.

local ProgressionConfig = require("./ProgressionConfig")

export type Visits = "Everyone" | "Friends" | "Nobody"

local visits: { { id: Visits, label: string, description: string } } = {
	{ id = "Everyone", label = "Everyone", description = "Anyone on the server may come in." },
	{
		id = "Friends",
		label = "Friends",
		description = "Only your Roblox friends, and players you let build.",
	},
	{ id = "Nobody", label = "Invited", description = "Only players you let build." },
}

-- Praise only. There is no bad rating, so nobody can use it to hurt somebody.
local ratings: { { stars: number, label: string } } = {
	{ stars = 1, label = "Nice" },
	{ stars = 2, label = "Great" },
	{ stars = 3, label = "Amazing" },
}

local rescueReward: ProgressionConfig.Reward = { cash = 40, xp = 25, materials = {} }

return table.freeze({
	visits = visits,

	-- How often the server looks for visitors who may not be where they are.
	guardSeconds = 0.5,
	-- Friendships can change while both are here.
	friendCheckSeconds = 300,

	ratings = ratings,
	-- A visitor must have looked around this long, and played a little, before their rating counts.
	rateAfterSeconds = 20,
	rateMinLevel = 2,
	-- Older ones are forgotten by the rater, and stay counted.
	ratingsKept = 300,

	-- Bunkers on the pedestals in the hub.
	showcaseCount = 3,
	showcaseSeconds = 30,

	-- How long another player has to answer, and before the same one can be asked again.
	requestSeconds = 20,
	askAgainSeconds = 30,

	-- What cooperation adds to the reward for a disaster, as shares of it.
	companionShare = 0.1, -- For each other survivor in the same bunker.
	mostCompanions = 3,
	friendShare = 0.1, -- Once, if one of them is a friend.
	everyoneShare = 0.1, -- When nobody on the server was knocked out.
	-- Someone counts as company after spending this share of the disaster in the same bunker.
	companionFrom = 0.5,

	-- Someone who would be knocked out can be helped up for this long, if anyone is there to do it.
	downSeconds = 25,
	rescueReachStuds = 14,
	-- "There to do it" means in the same bunker, or this close.
	rescueNearStuds = 80,
	rescueHoldSeconds = 1.5,
	rescuedHealthShare = 0.5,
	rescuedSafeSeconds = 6,
	mostRescuesEach = 2, -- Times one player can be helped up in one disaster.
	rescueReward = rescueReward,
	mostRescueRewards = 3, -- For one rescuer in one disaster.
})
