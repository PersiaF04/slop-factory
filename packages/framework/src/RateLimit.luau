--!strict
-- Token bucket per key (usually a player's UserId). Call `forget` when the player leaves.

export type RateLimit = {
	allow: (self: RateLimit, key: any) -> boolean,
	forget: (self: RateLimit, key: any) -> (),
	size: (self: RateLimit) -> number,
}

local RateLimit = {}

-- `capacity` requests in a burst, refilled at `perSecond`. `clock` is injectable for tests.
function RateLimit.new(capacity: number, perSecond: number, clock: (() -> number)?): RateLimit
	local now = clock or os.clock
	local buckets: { [any]: { tokens: number, at: number } } = {}

	local limiter = {}

	function limiter.allow(_self: RateLimit, key: any): boolean
		local t = now()
		local bucket = buckets[key]
		if not bucket then
			bucket = { tokens = capacity, at = t }
			buckets[key] = bucket
		end
		bucket.tokens = math.min(capacity, bucket.tokens + (t - bucket.at) * perSecond)
		bucket.at = t
		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	function limiter.forget(_self: RateLimit, key: any)
		buckets[key] = nil
	end

	-- Live bucket count: grows unboundedly unless `forget` runs on PlayerRemoving.
	function limiter.size(_self: RateLimit): number
		local n = 0
		for _ in buckets do
			n += 1
		end
		return n
	end

	return limiter :: RateLimit
end

return RateLimit
