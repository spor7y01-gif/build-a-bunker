--!strict
-- How a character moves while using each tool model, keyed by the file name in assets/models.
-- Angles are degrees from the character's rest pose, where the arms hang straight down. X lifts an arm
-- forward, and Y turns it left (positive) or right.
local PoseTrack = require("../Util/PoseTrack")

export type ToolMotion = {
	cycleSeconds: number, -- One swing. Keep it within the cooldown of every tool that uses it.
	impactAt: number, -- Where in the cycle the tool hits, from 0 to 1.
	finishCycle: boolean, -- A tap still plays the whole swing.
	frames: { PoseTrack.Keyframe },
}

-- Raise overhead, then bring the point down in front.
local pickaxe: ToolMotion = {
	cycleSeconds = 0.4,
	impactAt = 0.5,
	finishCycle = true,
	frames = {
		{
			at = 0,
			ease = "Smooth",
			pose = {
				Waist = { 0, 0, 0 },
				RightShoulder = { 95, 0, 0 },
				RightElbow = { 20, 0, 0 },
				RightWrist = { -10, 0, 0 },
				LeftShoulder = { 80, -35, 0 },
				LeftElbow = { 20, 0, 0 },
			},
		},
		{
			at = 0.28,
			ease = "Smooth",
			pose = {
				Waist = { 10, -8, 0 },
				RightShoulder = { 150, 0, 0 },
				RightElbow = { 35, 0, 0 },
				RightWrist = { 0, 0, 0 },
				LeftShoulder = { 135, -35, 0 },
				LeftElbow = { 35, 0, 0 },
			},
		},
		{
			at = 0.5,
			ease = "Strike",
			pose = {
				Waist = { -24, 4, 0 },
				RightShoulder = { 62, 0, 0 },
				RightElbow = { 5, 0, 0 },
				RightWrist = { -58, 0, 0 },
				LeftShoulder = { 50, -35, 0 },
				LeftElbow = { 10, 0, 0 },
			},
		},
		{
			at = 1,
			ease = "Smooth",
			pose = {
				Waist = { 0, 0, 0 },
				RightShoulder = { 95, 0, 0 },
				RightElbow = { 20, 0, 0 },
				RightWrist = { -10, 0, 0 },
				LeftShoulder = { 80, -35, 0 },
				LeftElbow = { 20, 0, 0 },
			},
		},
	},
}

-- Point the blade forward, pull back, thrust into the ground, then lift the load.
local shovel: ToolMotion = {
	cycleSeconds = 0.4,
	impactAt = 0.5,
	finishCycle = true,
	frames = {
		{
			at = 0,
			ease = "Smooth",
			pose = {
				Waist = { 0, 0, 0 },
				RightShoulder = { 45, 0, 0 },
				RightElbow = { 45, 0, 0 },
				RightWrist = { -75, 0, 0 },
				LeftShoulder = { 60, -30, 0 },
				LeftElbow = { 15, 0, 0 },
			},
		},
		{
			at = 0.25,
			ease = "Smooth",
			pose = {
				Waist = { 6, -14, 0 },
				RightShoulder = { 5, 0, 0 },
				RightElbow = { 85, 0, 0 },
				RightWrist = { -95, 0, 0 },
				LeftShoulder = { 45, -30, 0 },
				LeftElbow = { 30, 0, 0 },
			},
		},
		{
			at = 0.5,
			ease = "Strike",
			pose = {
				Waist = { -28, 10, 0 },
				RightShoulder = { 65, 0, 0 },
				RightElbow = { 10, 0, 0 },
				RightWrist = { -85, 0, 0 },
				LeftShoulder = { 75, -30, 0 },
				LeftElbow = { 5, 0, 0 },
			},
		},
		{
			at = 0.75,
			ease = "Smooth",
			pose = {
				Waist = { 4, 0, 0 },
				RightShoulder = { 70, 0, 0 },
				RightElbow = { 40, 0, 0 },
				RightWrist = { -55, 0, 0 },
				LeftShoulder = { 85, -30, 0 },
				LeftElbow = { 15, 0, 0 },
			},
		},
		{
			at = 1,
			ease = "Smooth",
			pose = {
				Waist = { 0, 0, 0 },
				RightShoulder = { 45, 0, 0 },
				RightElbow = { 45, 0, 0 },
				RightWrist = { -75, 0, 0 },
				LeftShoulder = { 60, -30, 0 },
				LeftElbow = { 15, 0, 0 },
			},
		},
	},
}

-- Short taps from the elbow.
local wrench: ToolMotion = {
	cycleSeconds = 0.4,
	impactAt = 0.5,
	finishCycle = true,
	frames = {
		{
			at = 0,
			ease = "Smooth",
			pose = {
				Waist = { 0, 0, 0 },
				RightShoulder = { 60, 0, 0 },
				RightElbow = { 50, 0, 0 },
				RightWrist = { -10, 0, 0 },
			},
		},
		{
			at = 0.25,
			ease = "Smooth",
			pose = {
				Waist = { 0, -8, 0 },
				RightShoulder = { 70, 0, 0 },
				RightElbow = { 85, 0, 0 },
				RightWrist = { 0, 0, 0 },
			},
		},
		{
			at = 0.5,
			ease = "Strike",
			pose = {
				Waist = { -8, 6, 0 },
				RightShoulder = { 55, 0, 0 },
				RightElbow = { 15, 0, 0 },
				RightWrist = { -35, 0, 0 },
			},
		},
		{
			at = 1,
			ease = "Smooth",
			pose = {
				Waist = { 0, 0, 0 },
				RightShoulder = { 60, 0, 0 },
				RightElbow = { 50, 0, 0 },
				RightWrist = { -10, 0, 0 },
			},
		},
	},
}

-- Hold the drill out with both hands while it kicks. The bit spins from its own Motion attributes.
local drill: ToolMotion = {
	cycleSeconds = 0.1,
	impactAt = 0.5,
	finishCycle = false,
	frames = {
		{
			at = 0,
			ease = "Smooth",
			pose = {
				Waist = { -10, 0, 0 },
				RightShoulder = { 58, 0, 0 },
				RightElbow = { 38, 0, 0 },
				RightWrist = { -4, 0, 0 },
				LeftShoulder = { 72, -28, 0 },
				LeftElbow = { 18, 0, 0 },
			},
		},
		{
			at = 0.5,
			ease = "Smooth",
			pose = {
				Waist = { -8, 1, 0 },
				RightShoulder = { 55, 0, 0 },
				RightElbow = { 44, 0, 0 },
				RightWrist = { -6, 0, 0 },
				LeftShoulder = { 69, -28, 0 },
				LeftElbow = { 23, 0, 0 },
			},
		},
		{
			at = 1,
			ease = "Smooth",
			pose = {
				Waist = { -10, 0, 0 },
				RightShoulder = { 58, 0, 0 },
				RightElbow = { 38, 0, 0 },
				RightWrist = { -4, 0, 0 },
				LeftShoulder = { 72, -28, 0 },
				LeftElbow = { 18, 0, 0 },
			},
		},
	},
}

local motions: { [string]: ToolMotion } = {
	Shovel = shovel,
	Pickaxe = pickaxe,
	RepairWrench = wrench,
	PowerDrill = drill,
}

return motions
