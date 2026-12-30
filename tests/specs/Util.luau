--!strict
local CellSet = require("../../src/shared/Util/CellSet")
local Grid = require("../../src/shared/Util/Grid")
local Lifecycle = require("../../src/shared/Util/Lifecycle")
local PoseTrack = require("../../src/shared/Util/PoseTrack")
local RateLimiter = require("../../src/shared/Util/RateLimiter")

local size = { x = 3, y = 4, z = 5 }

return {
	["grid indices round-trip and are unique"] = function()
		local seen = {}
		for y = 0, 3 do
			for z = 0, 4 do
				for x = 0, 2 do
					local index = Grid.toIndex(size, x, y, z)
					assert(not seen[index], "duplicate index")
					seen[index] = true
					local rx, ry, rz = Grid.fromIndex(size, index)
					assert(rx == x and ry == y and rz == z, "wrong cell")
				end
			end
		end
		assert(seen[0] and seen[Grid.count(size) - 1], "indices do not span the grid")
	end,

	["grid rejects hostile coordinates"] = function()
		for _, bad in { -1, 3, 0.5, 0 / 0, math.huge, "1", {} } :: { any } do
			assert(not Grid.contains(size, bad, 0, 0), `accepted {bad}`)
		end
		assert(not Grid.contains(size, nil, 0, 0), "accepted nil")
	end,

	["cell set survives serialization"] = function()
		local set = assert(CellSet.new(20))
		for _, index in { 0, 7, 8, 19 } do
			set.add(index)
		end
		local copy = assert(CellSet.new(20, set.serialize()))
		for index = 0, 19 do
			assert(copy.has(index) == (table.find({ 0, 7, 8, 19 }, index) ~= nil), `cell {index}`)
		end
	end,

	["cell set rejects corrupt data"] = function()
		assert(CellSet.new(20, "00") == nil, "accepted wrong length")
		assert(CellSet.new(20, "zz0000") == nil, "accepted non-hex")
	end,

	["rate limiter allows a burst, then refills"] = function()
		local limiter = RateLimiter.new(2, 1)
		assert(limiter.tryConsume("a", 0) and limiter.tryConsume("a", 0), "burst refused")
		assert(not limiter.tryConsume("a", 0), "over-burst allowed")
		assert(limiter.tryConsume("b", 0), "keys share a bucket")
		assert(limiter.tryConsume("a", 1), "did not refill")
		assert(not limiter.tryConsume("a", 1), "refilled too much")
	end,

	["pose track hits its keyframes and moves between them"] = function()
		local frames: { PoseTrack.Keyframe } = {
			{ at = 0, ease = "Smooth", pose = { Arm = { 0, 0, 10 } } },
			{ at = 0.5, ease = "Strike", pose = { Arm = { 100, 0, 10 } } },
			{ at = 1, ease = "Smooth", pose = { Arm = { 0, 0, 10 } } },
		}
		local function arm(progress: number): number
			return PoseTrack.sample(frames, progress).Arm[1]
		end
		assert(arm(0) == 0 and arm(0.5) == 100 and arm(1) == 0, "missed a keyframe")
		assert(arm(0.25) == 25, "a strike should start slowly")
		assert(arm(0.75) == 50, "a smooth move should be halfway")
		assert(arm(-1) == 0 and arm(2) == 0, "did not stay inside the cycle")
		assert(PoseTrack.sample(frames, 0.3).Arm[3] == 10, "changed an axis that holds still")
	end,

	["lifecycle runs every Init before any Start"] = function()
		local calls = {}
		local function module(name: string)
			return {
				Name = name,
				Init = function()
					table.insert(calls, `init{name}`)
				end,
				Start = function()
					table.insert(calls, `start{name}`)
				end,
			}
		end
		Lifecycle.run({ module("A"), module("B") })
		assert(table.concat(calls, " ") == "initA initB startA startB", table.concat(calls, " "))
		assert(not pcall(Lifecycle.run, { module("A"), module("A") }), "allowed duplicate names")
	end,
}
