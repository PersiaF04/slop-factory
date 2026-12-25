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
		t.expect(
			string.find(kite.reason, "median session 5.5 min of 1180 first plays, under 8", 1, true),
			kite.reason
		)
		t.expect(kite.universeId == "4100000001" and kite.cohort == 1180)
		t.expect(kite.audience == "all-ages" and result.report.tiers[1].games == 2)
		t.expect(broken.verdict == "iterate" and string.find(broken.error, "HTTP 500", 1, true))
		t.expect(result.status == "failed" and result.message == "2 games, 0 ad cohorts, 1 failed")
		t.expect(result.report.date == "2026-12-24" and result.report.thresholds.minCohort == 1000)
		t.expect(not string.find(serde.encode("json", result.report), '"k"', 1, true), "no key")
	end)
	t.test("an ad cohort is reported apart and never gets an organic verdict", function()
		local keyed = table.clone(opts) :: any
		keyed.key, keyed.adTests = "k", { "kite-rush" }
		local report = Job.run(keyed).report
		t.expect(#report.games == 1 and report.games[1].slug == "broken", "organic games only")
		local kite = report.ads[1]
		t.expect(#report.ads == 1 and kite.slug == "kite-rush" and kite.d1 == 0.142)
		t.expect(kite.verdict == nil and string.find(kite.reason, "ad cohort", 1, true))
		t.expect(report.tiers[1].games == 1, "tiers count organic games only")
	end)

	t.test("factory.yaml lists no ad test by default", function()
		local factory = serde.decode("yaml", fs.readFile("factory.yaml"))
		t.expect(type(factory.ads.running) == "table" and #factory.ads.running == 0)
	end)
end
