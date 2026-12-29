-- Kite Dive courses (#1756 V1): sites, the daily seed, gold rings, scoring, landing, stars.
local D = require("../templates/simulator/src/shared/DiveCourse")

return function(t)
	t.test("five sites from the early zones, one more every 3 dive levels", function()
		local sites = D.sites({ "meadow", "dunes", "canyon", "glacier", "storm", "space" }, 1400)
		t.expect(#sites == 5 and sites[1].unlock == 1 and sites[5].unlock == 13, "unlock levels")
		-- from the spec's base, RISE higher each site out (#1756: the base was a fixed 500)
		t.expect(sites[1].height == 1400 and sites[5].height == 1400 + 4 * D.RISE, "higher out")
		t.expect(
			#D.open(sites, 1) == 1 and #D.open(sites, 7) == 3 and #D.open(sites, 99) == 5,
			"opens"
		)
		t.expect(#D.sites({ "a", "b" }, 1400) == 2, "fewer zones, fewer sites")
	end)

	t.test("the daily seed holds all day and turns at midnight UTC", function()
		local day = 20000 * D.DAY
		t.expect(D.daily(day + 10, 1) == D.daily(day + D.DAY - 1, 1), "all day")
		t.expect(
			D.daily(day + D.DAY, 1) ~= D.daily(day, 1) and D.daily(day, 2) ~= D.daily(day, 1),
			"new day, new site"
		)
	end)

	t.test("gold rings sit off the line, about a third, never on the last ring", function()
		local total = 0
		for seed = 1, 50 do
			local golds = D.golds(seed, 9)
			t.expect(golds[9] == nil, "never the last")
			for _, off in golds do
				total += 1
				t.expect(math.abs(off) >= 18 and math.abs(off) <= 28, "off the main line")
			end
		end
		t.expect(total > 50 * 8 * 0.2 and total < 50 * 8 * 0.5, `about a third ({total})`)
	end)

	t.test("deeper, gold, fast and combo rings pay more", function()
		t.expect(D.points(9, 9, false, false, 0) > D.points(1, 9, false, false, 0), "deeper")
		t.expect(D.points(3, 9, true, false, 0) == D.points(3, 9, false, false, 0) * D.GOLD, "gold")
		t.expect(D.points(3, 9, false, true, 0) > D.points(3, 9, false, false, 0), "fast")
		t.expect(
			D.points(3, 9, false, false, 4) == math.floor(D.points(3, 9, false, false, 0) * 2),
			"combo"
		)
	end)

	t.test("the island drifts, landings grade, stars scale to the course", function()
		t.expect(math.abs(D.drift(5, 0) - D.drift(5, D.DRIFT.period)) < 1e-9, "periodic")
		t.expect(math.abs(D.drift(5, 1.3)) <= D.DRIFT.amp, "within its sway")
		t.expect(
			D.landing(2, 10) == "bullseye"
				and D.landing(8, 10) == "on"
				and D.landing(11, 10) == "miss",
			"grades"
		)
		local best = D.best(9, D.golds(3, 9))
		t.expect(
			D.stars(best, best) == 3 and D.stars(best * 0.5, best) == 2 and D.stars(1, best) == 1,
			"stars"
		)
	end)
end
