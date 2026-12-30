--!strict
-- Token bucket per key. The caller passes the time in, which keeps this module free of Roblox APIs.

type Bucket = { tokens: number, updatedAt: number }

export type RateLimiter = {
	tryConsume: (key: any, now: number) -> boolean,
	forget: (key: any) -> (),
}

local RateLimiter = {}

-- capacity: how many calls can arrive in one burst. refillPerSecond: the sustained rate.
function RateLimiter.new(capacity: number, refillPerSecond: number): RateLimiter
	assert(capacity >= 1, "capacity must be at least 1")
	assert(refillPerSecond > 0, "refillPerSecond must be positive")

	local buckets: { [any]: Bucket } = {}

	local function tryConsume(key: any, now: number): boolean
		local bucket = buckets[key]
		if not bucket then
			bucket = { tokens = capacity, updatedAt = now }
			buckets[key] = bucket
		end

		local elapsed = math.max(0, now - bucket.updatedAt)
		bucket.tokens = math.min(capacity, bucket.tokens + elapsed * refillPerSecond)
		bucket.updatedAt = now

		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	local function forget(key: any)
		buckets[key] = nil
	end

	return { tryConsume = tryConsume, forget = forget }
end

return RateLimiter
