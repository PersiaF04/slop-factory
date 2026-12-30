--!strict
-- A per-player token bucket for the simulator's spam-prone intents (#1756 server audit):
-- `capacity` calls in a burst, then `refillPerSec` tokens a second. The same algorithm the
-- framework's RateLimit runs inside Remote.guard, kept in the template's shared folder so a
-- server module can build its own bucket without a new init.server local. Pure — `clock`
-- injects a deterministic time for Lune specs.
--
-- `take` spends one token for a key (a player's UserId, so `forget` on PlayerRemoving frees
-- the bucket). `allow` and `forget` keep Remote.guard's limiter shape, and every call works
-- dotted (`b.take(key)`) or coloned (`b:take(key)`): a colon call's self is ignored.
local RateLimit = {}

export type Bucket = {
	take: (a: any, b: any?) -> boolean,
	allow: (a: any, b: any?) -> boolean,
	forget: (a: any, b: any?) -> (),
}

function RateLimit.new(capacity: number, refillPerSec: number, clock: (() -> number)?): Bucket
	local now = clock or os.clock
	local buckets: { [any]: { tokens: number, at: number } } = {}
	-- `b.take(key)` and `b:take(key)` reach the same key: the colon call's self sits in `a`.
	local function key(a: any, b: any?): any
		return if b == nil then a else b
	end
	local function spend(a: any, b: any?): boolean
		local k, t = key(a, b), now()
		local bucket = buckets[k]
		if not bucket then
			bucket = { tokens = capacity, at = t }
			buckets[k] = bucket
		end
		bucket.tokens = math.min(capacity, bucket.tokens + (t - bucket.at) * refillPerSec)
		bucket.at = t
		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end
	return {
		take = spend,
		allow = spend,
		forget = function(a: any, b: any?)
			buckets[key(a, b)] = nil
		end,
	}
end

return table.freeze(RateLimit)
