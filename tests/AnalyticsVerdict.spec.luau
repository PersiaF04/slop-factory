local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Verdict = require("../tools/analytics/verdict")

local NONE = {} -- marks a metric the query did not return

return function(t)
	local config =
		Verdict.validate(serde.decode("json", fs.readFile("tools/analytics/thresholds.json")))
	local n = config.minCohort
	local strong = { cohort = n, d1 = 0.12, d7 = 0.04, d30 = 0.025, session = 14, bounce = 0.2 }
	local function with(changes)
		local m = table.clone(strong)
		for k, v in changes do
			m[k] = if v == NONE then nil else v
		end
		return Verdict.decide(m, config)
	end

	t.test("the committed config holds the researched rule", function()
		t.expect(n == 1000 and config.kill.d1 == 0.05 and config.keep.d1 == 0.1)
		t.expect(config.keep.sessionMinutes == 8 and config.scale.d7 == 0.03)
		t.expect(config.scale.maxBounce == 0.25 and config.scale.sessionBand[2] == 20)
	end)

	t.test("kill under 5% D1, iterate from 5% up to 10%, both citing the cohort", function()
		local verdict, reason = with({ d1 = 0.049 })
		t.expect(verdict == "kill" and string.find(reason, "of 1000 first plays", 1, true))
		t.expect(with({ d1 = 0.05 }) == "iterate" and with({ d1 = 0.099 }) == "iterate")
	end)

	t.test("keep needs 10% D1 and an 8 min median session, inclusive", function()
		t.expect(with({ d1 = 0.1, d7 = 0.01 }) == "keep")
		t.expect(with({ session = 8 }) == "keep")
		local verdict, reason = with({ session = 7.9 })
		t.expect(verdict == "iterate" and string.find(reason, "under 8 min", 1, true))
		t.expect(with({ session = NONE }) == "iterate")
	end)

	t.test("scale needs D7, a D30 that holds, low bounce and the session band", function()
		local verdict, reason = with({})
		t.expect(verdict == "scale" and string.find(reason, "of 1000 first plays", 1, true))
		t.expect(with({ d7 = 0.029 }) == "keep" and with({ d7 = NONE }) == "keep")
		local _, collapse = with({ d30 = 0.019 })
		t.expect(with({ d30 = 0.019 }) == "keep" and string.find(collapse, "collapsing", 1, true))
		t.expect(with({ d30 = NONE }) == "keep" and with({ bounce = 0.25 }) == "keep")
		t.expect(with({ bounce = NONE }) == "keep" and with({ d30 = 0.02 }) == "scale")
		t.expect(with({ session = 11.9 }) == "keep" and with({ session = 20.1 }) == "keep")
		t.expect(with({ session = 12 }) == "scale" and with({ session = 20 }) == "scale")
	end)

	t.test("under 1,000 first plays nothing is judged", function()
		local verdict, reason = with({ cohort = n - 1, d1 = 0 })
		t.expect(verdict == "iterate" and string.find(reason, "999 first plays", 1, true))
		t.expect(Verdict.decide({}, config) == "iterate")
		t.expect(with({ d1 = NONE }) == "iterate")
	end)

	t.test("rejects broken thresholds with the field name", function()
		local function message(changes)
			local copy = serde.decode("json", fs.readFile("tools/analytics/thresholds.json"))
			for k, v in changes do
				copy[k] = if v == NONE then nil else v
			end
			local ok, err = pcall(Verdict.validate, copy)
			return if ok then "" else tostring(err)
		end
		t.expect(string.find(message({ minCohort = 0 }), "minCohort", 1, true))
		t.expect(
			string.find(message({ keep = { d1 = 1.5, sessionMinutes = 8 } }), "keep.d1", 1, true)
		)
		t.expect(string.find(message({ kill = { d1 = 0.2 } }), "must not exceed", 1, true))
		local band = { d7 = 0.03, d30OfD7 = 0.5, maxBounce = 0.25, sessionBand = { 20, 12 } }
		t.expect(string.find(message({ scale = band }), "sessionBand", 1, true))
		t.expect(string.find(message({ scale = NONE }), "scale must be", 1, true))
		local slow = message({ keep = { d1 = 0.1, sessionMinutes = 0 } })
		t.expect(string.find(slow, "keep.sessionMinutes", 1, true))
	end)
end
