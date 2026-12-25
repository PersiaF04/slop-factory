local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Job = require("../tools/analytics/job")
local Verdict = require("../tools/analytics/verdict")

local function read(path)
	return serde.decode("json", fs.readFile(path))
end

return function(t)
	local fixture = read("tools/analytics/fixtures/query-response.json")
	local opts = {
		date = "2026-12-24",
		thresholds = Verdict.validate(read("tools/analytics/thresholds.json")),
		specs = {
			{ slug = "kite-rush", name = "Kite Rush", publish = { universeId = 4100000001 } },
			{ slug = "unpublished", name = "Unpublished" },
			{ slug = "broken", name = "Broken", publish = { universeId = 77 } },
		},
		http = function(request)
			local broken = string.find(request.url, "/77/", 1, true)
			return { ok = not broken, status = if broken then 500 else 200, body = fixture }
		end,
	}

	t.test("skips with a notice and no requests when the key is absent", function()
		local unkeyed = table.clone(opts) :: any
		unkeyed.http = error
		local result = Job.run(unkeyed)
		t.expect(result.status == "skipped" and result.report == nil)
	end)

	t.test("reports every published game with a verdict, and a failure fails the run", function()
		local keyed = table.clone(opts) :: any
		keyed.key = "k"
		local result = Job.run(keyed)
		local kite, broken = result.report.games[1], result.report.games[2]
		t.expect(#result.report.games == 2, "unpublished games are left out")
		t.expect(kite.slug == "kite-rush" and kite.d1 == 0.142 and kite.verdict == "iterate")
		t.expect(string.find(kite.reason, "median session no data of 1180", 1, true), kite.reason)
		t.expect(kite.universeId == "4100000001" and kite.cohort == 1180)
		t.expect(kite.audience == "all-ages" and result.report.tiers[1].games == 2)
		t.expect(broken.verdict == "iterate" and string.find(broken.error, "HTTP 500", 1, true))
		t.expect(result.status == "failed" and result.message == "2 games, 1 failed")
		t.expect(result.report.date == "2026-12-24" and result.report.thresholds.minCohort == 1000)
		t.expect(not string.find(serde.encode("json", result.report), '"k"', 1, true), "no key")
	end)
end
