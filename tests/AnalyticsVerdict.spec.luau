local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Verdict = require("../tools/analytics/verdict")

local NONE = {} -- marks a metric the query did not return

return function(t)
	local config =
		Verdict.validate(serde.decode("json", fs.readFile("tools/analytics/thresholds.json")))
	local n = config.minCohort
	local strong = { cohort = n, d1 = 0.12, d7 = 0.04, session = 14 }
	local function with(changes)
		local m = table.clone(strong)
		for k, v in changes do
			m[k] = if v == NONE then nil else v
		end
		return Verdict.decide(m, config)
	end

	t.test("the committed config holds the researched rule", function()
		t.expect(n == 1000 and config.kill.d1 == 0.05 and config.keep.d1 == 0.1)
		t.expect(config.keep.sessionMinutes == 8)
	end)

	t.test("kill under 5% D1, iterate from 5% up to 10%, both citing the cohort", function()
		local verdict, reason = with({ d1 = 0.049 })
		t.expect(verdict == "kill" and string.find(reason, "of 1000 first plays", 1, true))
		t.expect(with({ d1 = 0.05 }) == "iterate" and with({ d1 = 0.099 }) == "iterate")
	end)

	t.test("keep needs 10% D1 and an 8 min median session, inclusive", function()
		t.expect(with({ d1 = 0.1 }) == "keep")
		t.expect(with({ session = 8 }) == "keep")
		local verdict, reason = with({ session = 7.9 })
		t.expect(verdict == "iterate" and string.find(reason, "under 8 min", 1, true))
		t.expect(with({ session = NONE }) == "iterate")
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
				copy[k] = v
			end
			local ok, err = pcall(Verdict.validate, copy)
			return if ok then "" else tostring(err)
		end
		t.expect(string.find(message({ minCohort = 0 }), "minCohort", 1, true))
		t.expect(
			string.find(message({ keep = { d1 = 1.5, sessionMinutes = 8 } }), "keep.d1", 1, true)
		)
		t.expect(string.find(message({ kill = { d1 = 0.2 } }), "must not exceed", 1, true))
		local slow = message({ keep = { d1 = 0.1, sessionMinutes = 0 } })
		t.expect(string.find(slow, "keep.sessionMinutes", 1, true))
	end)
end
