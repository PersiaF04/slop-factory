--!strict
-- CoinBurst (#1138, change 7 of #1131): the pure rules of a reward's fly-to-counter. A grant
-- bursts into 1-3 paper coins (toned down, Persia 12-26; more digits, more coins, inside FxPool.BUDGET.coins), launched
-- 20-50 ms apart so the whole burst leaves inside SPREAD. While coins are in the air the
-- counter holds its number; later grants of that currency join the flight, and the landing
-- counts up to the server's latest value. HOLD is the longest a counter waits for its coins.
local CoinBurst = {}

CoinBurst.MIN, CoinBurst.MAX = 1, 3 -- coins a burst: a light touch, not a shower
CoinBurst.GAP_MIN, CoinBurst.GAP_MAX = 0.02, 0.05 -- seconds between launches
CoinBurst.SPREAD = 0.15 -- seconds from the first launch to the last
-- scatter + fly + the last launch is 0.49 s; past this a landing is forced (a lost tween).
CoinBurst.HOLD = 1

-- Coins for a grant of `amount`: 1 for 1-9, one more each digit, at most 3; 0 for none.
function CoinBurst.count(amount: number): number
	if amount <= 0 or amount ~= amount then
		return 0
	end
	local digits = math.floor(math.log10(math.max(amount, 1)))
	return math.clamp(CoinBurst.MIN + digits, CoinBurst.MIN, CoinBurst.MAX)
end

-- Seconds between launches for `n` coins: SPREAD shared out, kept within 20-50 ms.
function CoinBurst.gap(n: number): number
	return math.clamp(CoinBurst.SPREAD / math.max(n - 1, 1), CoinBurst.GAP_MIN, CoinBurst.GAP_MAX)
end

-- One counter's flights: begin() is true when a burst should launch, false when coins are
-- already up (the grant joins them); land(id) is true once for the flight `id` names.
function CoinBurst.new()
	local flight, up = 0, false
	local b = {}
	function b.begin(): (boolean, number)
		if up then
			return false, flight
		end
		flight += 1
		up = true
		return true, flight
	end
	function b.land(id: number): boolean
		if not up or id ~= flight then
			return false
		end
		up = false
		return true
	end
	function b.up(): boolean
		return up
	end
	return table.freeze(b)
end

return table.freeze(CoinBurst)
