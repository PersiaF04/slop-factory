-- The nightly job's dashboard export (#354): the dashboard renders real query results.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Export = require("../tools/analytics/export")
local Job = require("../tools/analytics/job")
local Metrics = require("../tools/dashboard/metrics")
local Render = require("../tools/dashboard/render")
local Verdict = require("../tools/analytics/verdict")

local function read(path)
	return serde.decode("json", fs.readFile(path))
end

return function(t)
	local fixture = read("tools/analytics/fixtures/query-response.json")
	local report = Job.run({
		key = "k",
		date = "2026-12-24",
		thresholds = Verdict.validate(read("tools/analytics/thresholds.json")),
		specs = {
			{ slug = "kite-rush", name = "Kite Rush", publish = { universeId = 4100000001 } },
			{ slug = "broken", name = "Broken", publish = { universeId = 77 } },
		},
		http = function(request)
			local broken = string.find(request.url, "/77/", 1, true)
			return { ok = not broken, status = if broken then 500 else 200, body = fixture }
		end,
	}).report

	t.test("release tags parse to dated v* versions only", function()
		local tags = "v1.2.0 2026-12-10\nnightly 2026-12-11\nv1.3.0 2026-12-16\n"
		local releases = Export.releases(tags)
		t.expect(#releases == 2 and releases[2].version == "v1.3.0", #releases)
		t.expect(releases[2].date == "2026-12-16" and #Export.releases("") == 0)
	end)

	t.test("the export is in the dashboard's format and leaves failed queries out", function()
		local export = Export.build(report, Export.releases("v1.3.0 2026-12-16"))
		t.expect(export.recordedAt == "2026-12-24" and #export.games == 1, "broken left out")
		local kite = export.games[1]
		local day = kite.days[1]
		t.expect(day.dau == 2400 and day.robux == 5160 and day.errors == 18, day.robux)
		t.expect(kite.cohorts[1].size == 1180 and kite.cohorts[1].d1 == 168)
		t.expect(kite.cohorts[1].d30 == 13, "D30 as players of the cohort")
		local summary = Metrics.summarize(kite)
		t.expect(math.abs(summary.robuxPerDau :: number - 2.15) < 1e-9)
		t.expect(
			math.abs(summary.errorRate :: number - 7.5) < 1e-9 and summary.hint == "kill",
			`{summary.errorRate} {summary.hint}`
		)
		local html = Render.html(serde.decode("json", serde.encode("json", export)), report)
		t.expect(
			string.find(html, "Kite Rush", 1, true)
				and string.find(html, "Recorded 2026-12-24", 1, true)
		)
	end)
end
