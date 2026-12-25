local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Metrics = require("../tools/dashboard/metrics")
local Render = require("../tools/dashboard/render")

local function near(a, b)
	return a ~= nil and math.abs(a - b) < 1e-9
end

return function(t)
	local fixture = serde.decode("json", fs.readFile("tools/dashboard/fixtures/sample.json"))

	t.test("summarizes the recorded fixture", function()
		local kite = Metrics.summarize(fixture.games[1])
		t.expect(near(kite.d1, 638 / 2000) and near(kite.d7, 209 / 2000), "pooled cohort retention")
		t.expect(near(kite.avgSessionSeconds, 720) and near(kite.robuxPerDau, 11400 / 4050))
		t.expect(kite.hint == "keep")
		local pebble = Metrics.summarize(fixture.games[2])
		t.expect(near(pebble.d1, 0.11) and pebble.hint == "kill")
	end)

	t.test("D30 sits next to D1 and D7, a dash without data", function()
		t.expect(near(Metrics.summarize(fixture.games[1]).d30, 100 / 2000))
		t.expect(Metrics.summarize(fixture.games[2]).d30 == nil)
		local html = Render.html(fixture)
		local d7 = string.find(html, "<dt>D7 retention</dt>", 1, true)
		local d30 = string.find(html, "<dt>D30 retention</dt><dd>5.0%</dd>", 1, true)
		t.expect(d7 and d30 and d30 > d7, "D30 follows D7")
		t.expect(string.find(html, "<dt>D30 retention</dt><dd>–</dd>", 1, true), "no D30 yet")
	end)

	t.test("plays per platform per clip, merged and ranked", function()
		local clips = Metrics.summarize(fixture.games[1]).clips
		t.expect(#clips == 3, `{#clips} rows`)
		t.expect(clips[1].platform == "tiktok" and clips[1].plays == 350, "repeats merge")
		t.expect(clips[2].platform == "reels" and clips[3].platform == "shorts", "ties by platform")
		t.expect(#Metrics.summarize(fixture.games[2]).clips == 0)
		local html = Render.html(fixture)
		t.expect(
			string.find(
				html,
				'<td>tiktok</td><td>kite-rush-1-hook-payoff-a</td><td class="n">350</td>',
				1,
				true
			),
			"clip row"
		)
		local _, tables = string.gsub(html, "<table>", "")
		t.expect(tables == 1, "no clip table for a game without clip plays")
	end)

	t.test("hint thresholds", function()
		t.expect(Metrics.hint(0.2, 0.05) == "iterate")
		t.expect(Metrics.hint(0.3, 0.02) == "kill" and Metrics.hint(0.25, 0.08) == "keep")
		t.expect(Metrics.hint(nil, 0.1) == "need data")
	end)

	t.test("missing data gives nil metrics, not errors", function()
		local empty = Metrics.summarize({ slug = "new", name = "New Game" })
		t.expect(empty.d1 == nil and empty.robuxPerDau == nil and empty.avgSessionSeconds == nil)
		local partial =
			Metrics.summarize({ slug = "p", name = "P", cohorts = { { size = 10, d1 = 3 } } })
		t.expect(near(partial.d1, 0.3) and partial.d7 == nil and partial.hint == "need data")
	end)

	t.test("renders the fixture as static, phone-width HTML", function()
		local html = Render.html(fixture)
		t.expect(
			string.find(html, 'name="viewport" content="width=device-width', 1, true),
			"viewport"
		)
		t.expect(string.find(html, "Kite Rush", 1, true) and string.find(html, "31.9%", 1, true))
		t.expect(string.find(html, 'class="hint kill"', 1, true), "kill hint shown")
		t.expect(not string.find(string.lower(html), "<script", 1, true), "no client code")
		t.expect(not string.find(html, "ROBLOX_OPEN_CLOUD_KEY", 1, true), "no credentials")
		local hostile = Render.html({ games = { { slug = "x", name = "<img onerror=x>" } } })
		t.expect(
			not string.find(hostile, "<img", 1, true) and string.find(hostile, "&lt;img", 1, true)
		)
	end)

	t.test("shows the nightly verdict by slug, whitelisted", function()
		local verdicts = { games = { { slug = "kite-rush", verdict = "iterate", arpdau = 2.15 } } }
		local html = Render.html(fixture, verdicts)
		t.expect(string.find(html, '<span class="hint iterate">iterate</span>', 1, true))
		t.expect(string.find(html, "<dd>2.15</dd>", 1, true), "ARPDAU")
		t.expect(select(2, string.gsub(html, "Nightly verdict", "")) == 1, "only matched games")
		t.expect(not string.find(Render.html(fixture), "Nightly verdict", 1, true))
		local hostile = { games = { { slug = "kite-rush", verdict = '"><script>' } } }
		t.expect(not string.find(Render.html(fixture, hostile), "<script", 1, true))
	end)

	t.test("error rate per 1k DAU and a spike flag after the latest release", function()
		local kite = Metrics.summarize(fixture.games[1])
		t.expect(near(kite.errorRate, 59 / 4050 * 1000) and kite.spikeAfter == "v1.3.0")
		local pebble = Metrics.summarize(fixture.games[2])
		t.expect(pebble.errorRate == nil and pebble.spikeAfter == nil, "no error data")
		local calm = {
			days = {
				{ date = "2026-12-01", dau = 1000, errors = 10 },
				{ date = "2026-12-02", dau = 1000, errors = 19 },
			},
			releases = {
				{ date = "2026-11-01", version = "v1" },
				{ date = "2026-12-02", version = "v2" },
			},
		}
		t.expect(select(2, Metrics.errors(calm)) == nil, "1.9x is not a spike")
		calm.days[2].errors = 21
		t.expect(select(2, Metrics.errors(calm)) == "v2", "latest release, over 2x")
		calm.days[1].errors = nil
		t.expect(select(2, Metrics.errors(calm)) == nil, "no baseline, no flag")
		local html = Render.html(fixture)
		t.expect(
			string.find(
				html,
				'<dd>14.6 <span class="hint kill">spike after v1.3.0</span></dd>',
				1,
				true
			)
		)
	end)
end
