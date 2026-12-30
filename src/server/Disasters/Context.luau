--!strict
-- What DisasterService hands to a disaster's module, and what the module must look like. A module holds
-- only what makes its disaster different. It must not change health, structures or rewards by itself,
-- because the service scales all of them fairly and keeps count.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DisasterCatalog = require(ReplicatedStorage.Shared.Config.DisasterCatalog)
local BunkerLayout = require(ReplicatedStorage.Shared.Util.BunkerLayout)
local BunkerSystems = require(ReplicatedStorage.Shared.Util.BunkerSystems)

-- Someone who can still be hurt.
export type Survivor = {
	player: Player,
	position: Vector3,
	-- "Exposed" is underground with nothing shut between them and the stairs.
	shelter: "Surface" | "Exposed" | "Sealed",
	plotId: number?, -- The plot they are on or under.
	cell: Vector3?, -- Nil on the surface.
	report: BunkerSystems.Report?, -- Of the bunker they are in, whoever owns it.
	difficulty: number,
}

export type Bunker = {
	plotId: number,
	owner: Player,
	difficulty: number,
	report: BunkerSystems.Report,
	placements: { BunkerLayout.Placement },
}

export type Strike = {
	style: "Lightning" | "Meteor" | "Crack", -- How clients draw it.
	position: Vector3, -- On the surface.
	radius: number,
	warningSeconds: number,
	damage: number, -- In the middle. Half of it at the edge.
	landed: (() -> ())?,
}

export type Context = {
	disaster: DisasterCatalog.Disaster,
	tuning: { [string]: number },
	random: Random,
	survivors: () -> { Survivor },
	-- Every bunker that can be damaged. Those of new players are left out.
	bunkers: () -> { Bunker },
	-- `amount` is at normal difficulty.
	hurt: (survivor: Survivor, amount: number) -> (),
	damage: (bunker: Bunker, placement: BunkerLayout.Placement, amount: number) -> (),
	-- Makes life harder for the bunker's systems. Lasts a moment, so call it in every Step. `chill` is in
	-- degrees at normal difficulty, and `airShare` is how much of the air from outside is still good.
	strain: (bunker: Bunker, chill: number, airShare: number) -> (),
	-- Cuts the bunker's power for a while.
	trip: (bunker: Bunker, seconds: number) -> (),
	-- Something hits the surface after a warning that players can see and run from.
	strike: (strike: Strike) -> (),
	-- Rock comes down in one cell after a warning.
	dropRock: (bunker: Bunker, cell: Vector3, warningSeconds: number, damage: number) -> (),
	-- Tells clients to show something. DisasterController lists the kinds.
	show: (kind: string, ...any) -> (),
	-- Runs something later, unless the disaster is over by then.
	after: (seconds: number, run: () -> ()) -> (),
}

-- Every function gets the seconds since the last call. `Recover` runs through the recovery period with
-- the share of it that has passed. `Finish` always runs, and must take away whatever is left.
export type Module = {
	Start: (context: Context) -> (),
	Step: (context: Context, deltaTime: number) -> (),
	Recover: (context: Context, share: number) -> (),
	Finish: (context: Context) -> (),
}

local Context = {}

-- For modules that do something every few seconds. Returns true when it is time.
function Context.timer(everySeconds: number, firstAfter: number?): (deltaTime: number) -> boolean
	local left = firstAfter or everySeconds
	return function(deltaTime: number): boolean
		left -= deltaTime
		if left > 0 then
			return false
		end
		left += everySeconds
		return true
	end
end

return Context
