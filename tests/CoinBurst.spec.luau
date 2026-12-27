-- CoinBurst (#1138): a reward's coin count, launch gap and one-flight-a-counter rules.
local CoinBurst = require("../templates/simulator/src/shared/CoinBurst")
local FxPool = require("../templates/simulator/src/client/ui/FxPool")

return function(t)
	-- 1-3 coins since Persia's 12-26 round asked for a lighter coin burst (was 4-8).
	t.test("a grant is 1-3 coins, more digits more coins, inside FxPool's budget", function()
		t.expect(CoinBurst.count(0) == 0 and CoinBurst.count(-5) == 0, "nothing for no grant")
		t.expect(CoinBurst.count(0 / 0) == 0, "and nothing for a NaN")
		t.expect(CoinBurst.count(1) == 1 and CoinBurst.count(9) == 1, "a small grant: 1")
		t.expect(CoinBurst.count(10) == 2 and CoinBurst.count(999) == 3, "a digit a coin")
		t.expect(CoinBurst.count(1e12) == 3 and CoinBurst.MAX <= FxPool.BUDGET.coins, "at most 3")
	end)

	t.test("launches are 20-50 ms apart and a burst leaves inside 150 ms", function()
		for n = CoinBurst.MIN, CoinBurst.MAX do
			local gap = CoinBurst.gap(n)
			t.expect(gap >= 0.02 and gap <= 0.05, `{n} coins: {gap}`)
			t.expect(gap * (n - 1) <= CoinBurst.SPREAD + 1e-9, `{n} coins leave in time`)
		end
		t.expect(
			math.abs(CoinBurst.gap(4) - 0.05) < 1e-9 and CoinBurst.gap(1) == 0.05,
			"few: 50 ms"
		)
	end)

	t.test("one flight a counter: grants join it, and only its own landing counts", function()
		local b = CoinBurst.new()
		local go, id = b.begin()
		t.expect(go and b.up(), "launch")
		local again, same = b.begin()
		t.expect(not again and same == id, "a grant mid-flight joins the coins up")
		t.expect(b.land(id) and not b.up(), "lands once")
		t.expect(not b.land(id), "the fallback after a landing does nothing")
		local _, next = b.begin()
		t.expect(next ~= id and not b.land(id) and b.up(), "a stale landing can't end a new one")
	end)
end
