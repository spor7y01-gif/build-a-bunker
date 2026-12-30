--!strict
-- Server-wide disasters. The disaster system reads these requirements and never checks for a
-- particular disaster by name, so a new disaster is a new entry here plus its visual effects.

export type Disaster = {
	id: string,
	displayName: string,
	weight: number, -- Relative chance of being picked.
	warningSeconds: number,
	durationSeconds: number,
	-- What a bunker must supply per occupant to be safe. Zero means the system is not tested.
	airPerOccupant: number,
	powerPerOccupant: number,
	waterPerOccupant: number,
	needsBlastDoor: boolean,
	surfaceDamagePerSecond: number,
	survivalReward: number,
}

local disasters: { Disaster } = {
	{
		id = "ToxicStorm",
		displayName = "Toxic Storm",
		weight = 5,
		warningSeconds = 45,
		durationSeconds = 60,
		airPerOccupant = 1,
		powerPerOccupant = 0,
		waterPerOccupant = 0,
		needsBlastDoor = true,
		surfaceDamagePerSecond = 8,
		survivalReward = 100,
	},
	{
		id = "Heatwave",
		displayName = "Heatwave",
		weight = 3,
		warningSeconds = 45,
		durationSeconds = 75,
		airPerOccupant = 0,
		powerPerOccupant = 0,
		waterPerOccupant = 1,
		needsBlastDoor = false,
		surfaceDamagePerSecond = 5,
		survivalReward = 140,
	},
	{
		id = "DeepFreeze",
		displayName = "Deep Freeze",
		weight = 3,
		warningSeconds = 45,
		durationSeconds = 75,
		airPerOccupant = 0,
		powerPerOccupant = 1,
		waterPerOccupant = 0,
		needsBlastDoor = true,
		surfaceDamagePerSecond = 6,
		survivalReward = 140,
	},
}

return disasters
