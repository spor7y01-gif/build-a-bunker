--!strict
-- Reads a pose out of a list of keyframes. A pose turns named character joints, in degrees.

export type Angles = { number } -- { x, y, z }
export type Pose = { [string]: Angles }
export type Keyframe = {
	at: number, -- Place in the cycle, from 0 to 1.
	ease: "Smooth" | "Strike", -- How this frame is reached. Strike speeds up until it lands.
	pose: Pose,
}

local PoseTrack = {}

-- Frames must start at 0, end at 1, and all name the same joints.
function PoseTrack.sample(frames: { Keyframe }, progress: number): Pose
	local t = math.clamp(progress, 0, 1)
	local index = 2
	while index < #frames and frames[index].at < t do
		index += 1
	end
	local from, to = frames[index - 1], frames[index]
	local between = (t - from.at) / (to.at - from.at)
	if to.ease == "Strike" then
		between = between * between
	else
		between = between * between * (3 - 2 * between)
	end

	local pose: Pose = {}
	for joint, goal in to.pose do
		local start = from.pose[joint]
		pose[joint] = {
			start[1] + (goal[1] - start[1]) * between,
			start[2] + (goal[2] - start[2]) * between,
			start[3] + (goal[3] - start[3]) * between,
		}
	end
	return pose
end

return PoseTrack
