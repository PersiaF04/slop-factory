local Tiers = require("../tools/analytics/tiers")

return function(t)
	t.test("the report splits retention, revenue and verdicts by audience tier", function()
		local split = Tiers.split({
			{ slug = "a", d1 = 0.2, d7 = 0.04, arpdau = 0.1, verdict = "keep" },
			{
				slug = "b",
				audience = "all-ages",
				d1 = 0.1,
				d7 = 0.02,
				arpdau = 0.3,
				verdict = "watch",
			},
			{ slug = "c", audience = "mature", d1 = 0.05, d7 = 0.005, verdict = "kill" },
			{ slug = "d", audience = "mature", error = "HTTP 500", verdict = "watch" },
		})
		t.expect(#split == 2, "teen has no games, so it is left out")
		local all, mature = split[1], split[2]
		t.expect(all.audience == "all-ages" and all.games == 2)
		t.expect(math.abs(all.d1 - 0.15) < 1e-9 and math.abs(all.arpdau - 0.2) < 1e-9)
		t.expect(all.verdicts.keep == 1 and all.verdicts.watch == 1)
		t.expect(
			mature.games == 2 and mature.d1 == 0.05 and mature.arpdau == nil,
			"means skip gaps"
		)
		t.expect(mature.verdicts.kill == 1 and mature.verdicts.watch == 1)
		t.expect(#Tiers.split({}) == 0)
	end)
end
