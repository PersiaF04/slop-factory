-- LevelBar (#1139): the bow-tail level bar's pure rules — where the bows sit, which ones a
-- fill change reaches, the shimmer's sweep and rest, the flutter's bounds and the stamp.
local LevelBar = require("../templates/simulator/src/shared/LevelBar")
local FxPool = require("../templates/simulator/src/client/ui/FxPool")

return function(t)
	t.test("bows sit at even steps and the last one is the goal at the end", function()
		t.expect(LevelBar.at(1, 8) == 0.125 and LevelBar.at(8, 8) == 1)
		t.expect(LevelBar.reached(4, 8, 0.5) and not LevelBar.reached(5, 8, 0.5))
		t.expect(LevelBar.reached(8, 8, 1), "a full bar reaches the goal bow")
	end)

	t.test("a rising fill reaches the bows it passes, each once", function()
		local got = LevelBar.crossed(0.1, 0.5, 8)
		t.expect(#got == 4 and got[1] == 1 and got[4] == 4, `got {#got}`)
		t.expect(#LevelBar.crossed(0.5, 0.5, 8) == 0, "no change, no pop")
		t.expect(#LevelBar.crossed(0.5, 0.6, 8) == 0, "between bows, no pop")
		t.expect(#LevelBar.crossed(0.25, 0.375, 8) == 1, "a spot exactly on a bow counts once")
	end)

	t.test("a drop (price paid, rebirth) reaches no bow", function()
		t.expect(#LevelBar.crossed(1, 0.04, 8) == 0)
	end)

	t.test("the shimmer sweeps -1 to 1, then rests off the bar", function()
		local s = LevelBar.SHIMMER
		t.expect(LevelBar.shimmer(0) == -1)
		t.expect(math.abs(LevelBar.shimmer(s.sweep / 2)) < 1e-6, "halfway is the bar's middle")
		t.expect(LevelBar.shimmer(s.sweep + 0.1) == -1, "the rest waits off the bar")
		local loop = s.sweep + s.rest
		t.expect(math.abs(LevelBar.shimmer(loop + s.sweep / 2)) < 1e-6, "and it loops")
		for i = 0, 40 do
			local x = LevelBar.shimmer(i * 0.13)
			t.expect(x >= -1 and x <= 1, `offset {x} stays on the gradient`)
		end
	end)

	t.test("bows flutter within bounds, still in no wind, out of step", function()
		for i = 1, 8 do
			for k = 0, 20 do
				local a = LevelBar.flutter(i, k * 0.11, 3)
				t.expect(math.abs(a) <= LevelBar.FLUTTER + 1e-9, "wind clamps to full")
			end
			t.expect(LevelBar.flutter(i, 1.3, 0) == 0, "no wind, no flutter")
		end
		t.expect(LevelBar.flutter(1, 0.4, 1) ~= LevelBar.flutter(2, 0.4, 1), "own phases")
	end)

	t.test("the stamp reads the HUD level; confetti fits the pool", function()
		t.expect(LevelBar.stamp(12) == "LEVEL 12!")
		t.expect(LevelBar.CONFETTI <= FxPool.BUDGET.coins, "flecks come from the image pool")
		t.expect(LevelBar.STAMP_FROM > 1 and LevelBar.STAMP_HOLD < 2)
	end)
end
