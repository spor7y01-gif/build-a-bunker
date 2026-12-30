--!strict
-- Every message a client may send. The server creates remotes from this list only, and each entry
-- must state its rate limit and check its arguments, so neither can be forgotten.

export type RemoteDefinition = {
	burst: number,
	perSecond: number,
	-- Checks shape only. Whether the player may do the action is the handler's job.
	validate: (...any) -> boolean,
}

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
		validate = function(...: any): boolean
			local userId, allowed = ...
			return select("#", ...) == 2
				and type(userId) == "number"
				and userId == userId
				and type(allowed) == "boolean"
		end,
	},
}

return definitions
