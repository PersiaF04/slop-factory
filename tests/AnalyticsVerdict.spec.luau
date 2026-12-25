local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Verdict = require("../tools/analytics/verdict")

return function(t)
	local config =
		Verdict.validate(serde.decode("json", fs.readFile("tools/analytics/thresholds.json")))

	t.test("the committed config holds the starting rule", function()
		t.expect(config.keep.d1 == 0.13 and config.keep.d7 == 0.03 and config.minCohort > 0)
	end)

	t.test("keep needs both rates at the bar, inclusive", function()
		local n = config.minCohort
		t.expect(Verdict.decide({ cohort = n, d1 = 0.13, d7 = 0.03 }, config) == "keep")
		t.expect(Verdict.decide({ cohort = n, d1 = 0.2, d7 = 0.029 }, config) == "watch")
		t.expect(Verdict.decide({ cohort = n, d1 = 0.129, d7 = 0.1 }, config) == "watch")
	end)

	t.test("kill when either rate falls below the kill bar", function()
		local n = config.minCohort
		t.expect(Verdict.decide({ cohort = n, d1 = 0.06, d7 = 0.05 }, config) == "kill")
		t.expect(Verdict.decide({ cohort = n, d1 = 0.12, d7 = 0.005 }, config) == "kill")
		t.expect(Verdict.decide({ cohort = n, d1 = 0.07, d7 = 0.01 }, config) == "watch")
	end)

	t.test("small or missing cohorts are watched, never judged", function()
		local n = config.minCohort
		t.expect(Verdict.decide({ cohort = n - 1, d1 = 0.5, d7 = 0.5 }, config) == "watch")
		t.expect(Verdict.decide({ cohort = n - 1, d1 = 0, d7 = 0 }, config) == "watch")
		t.expect(Verdict.decide({ d1 = 0.5, d7 = 0.5 }, config) == "watch")
		t.expect(Verdict.decide({ cohort = n, d1 = 0.5 }, config) == "watch")
	end)

	t.test("rejects broken thresholds with the field name", function()
		local function message(thresholds)
			local ok, err = pcall(Verdict.validate, thresholds)
			return if ok then "" else tostring(err)
		end
		t.expect(string.find(message({ keep = {}, kill = {} }), "minCohort", 1, true))
		local bad = { minCohort = 10, keep = { d1 = 1.5, d7 = 0.03 }, kill = { d1 = 0, d7 = 0 } }
		t.expect(string.find(message(bad), "keep.d1", 1, true))
		local inverted =
			{ minCohort = 10, keep = { d1 = 0.1, d7 = 0.03 }, kill = { d1 = 0.2, d7 = 0 } }
		t.expect(string.find(message(inverted), "must not exceed", 1, true))
	end)
end
