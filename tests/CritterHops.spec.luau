-- CritterHops (#1217): the following critters' equip hops and landing squash.
local CritterHops = require("../templates/simulator/src/shared/CritterHops")

return function(t)
	local k = CritterHops.TUNING

	t.test("a hop rises and falls, the second lower, then rests", function()
		t.expect(CritterHops.hop(0, 1) == 0, "starts on the ground")
		local first = CritterHops.hop(k.hopTime / 2, 1)
		local second = CritterHops.hop(k.hopTime * 1.5, 1)
		t.expect(math.abs(first - k.hop) < 1e-9, "the first hop peaks at its height")
		t.expect(math.abs(second - k.hop * k.second) < 1e-9, "the second is lower")
		t.expect(CritterHops.hop(k.hopTime * 2, 1) == 0, "two hops, then still")
		t.expect(CritterHops.hop(10, 1) == 0 and CritterHops.hop(-1, 1) == 0)
		for i = 0, 20 do
			t.expect(CritterHops.hop(i * 0.03, 1) >= 0, "never below the bob")
		end
	end)

	t.test("a row hops left to right, and not at all when gated", function()
		t.expect(CritterHops.hop(k.stagger / 2, 2) == 0, "slot 2 waits its stagger")
		local a = CritterHops.hop(k.hopTime / 2, 1)
		local b = CritterHops.hop(k.hopTime / 2 + k.stagger, 2)
		t.expect(math.abs(a - b) < 1e-9, "each slot runs the same hop, later")
		t.expect(CritterHops.hop(k.hopTime / 2, 1, true) == 0, "still under reduced motion")
	end)

	t.test("impact grows with the fall and is clamped", function()
		t.expect(CritterHops.impact(0) == 0 and CritterHops.impact(k.minFall) == 0)
		t.expect(CritterHops.impact(k.fullFall) == 1 and CritterHops.impact(500) == 1)
		t.expect(CritterHops.impact(30) < CritterHops.impact(50), "monotone")
	end)

	t.test("a landing dips and nods, springs back and settles", function()
		local dip, nod = CritterHops.land(0, 1)
		t.expect(math.abs(dip + k.dip) < 1e-9 and math.abs(nod - k.nod) < 1e-9, "down and forward")
		local soft = CritterHops.land(0, 0.25)
		t.expect(math.abs(soft + k.dip * 0.25) < 1e-9, "a soft landing squashes less")
		local over = false
		for i = 1, 30 do
			local y = CritterHops.land(i / 30 * k.landTime, 1)
			over = over or y > 0
			t.expect(math.abs(y) <= k.dip + 1e-9, "never past the squash")
		end
		t.expect(over, "it springs past rest")
		local y, a = CritterHops.land(k.landTime, 1)
		t.expect(y == 0 and a == 0, "settled by landTime")
		local gy, ga = CritterHops.land(0, 1, true)
		t.expect(gy == 0 and ga == 0, "still under reduced motion")
		local ny = CritterHops.land(0, 0)
		t.expect(ny == 0, "no impact, no squash")
	end)
end
