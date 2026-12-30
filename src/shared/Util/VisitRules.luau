--!strict
-- Who may be in a bunker and who may build there.

local SocialConfig = require("../Config/SocialConfig")

export type Situation = {
	visits: string, -- An id from SocialConfig.
	friendsBuild: boolean,
	isOwner: boolean,
	isFriend: boolean,
	isBuilder: boolean, -- Named by the owner.
	isBlocked: boolean,
}

local VisitRules = {}

function VisitRules.isChoice(id: any): boolean
	for _, choice in SocialConfig.visits do
		if choice.id == id then
			return true
		end
	end
	return false
end

function VisitRules.mayBuild(now: Situation): boolean
	if now.isOwner then
		return true
	end
	return not now.isBlocked and (now.isBuilder or (now.friendsBuild and now.isFriend))
end

function VisitRules.mayVisit(now: Situation): boolean
	if now.isOwner then
		return true
	elseif now.isBlocked then
		return false
	elseif VisitRules.mayBuild(now) or now.visits == "Everyone" then
		return true
	end
	return now.visits == "Friends" and now.isFriend
end

return VisitRules
