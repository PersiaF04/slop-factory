-- Template scorecard (#295 part 5): every bar item scored for every template, unmeasured
-- items fail, and docs/scorecard.md stays current and linked from the README.
local fs = require("@lune/fs")
local Score = require("../tools/scorecard/score")

return function(t)
	local rows = Score.all("templates")

	t.test("scores every template on every bar item", function()
		t.expect(#rows == #fs.readDir("templates"), "a template is missing from the scorecard")
		t.expect(#Score.ITEMS == 9, "the #295 bar has nine items")
		for _, row in rows do
			for _, item in Score.ITEMS do
				local r = row.results[item.key]
				t.expect(r and r.note ~= "", `{row.name} has no {item.title} result`)
			end
		end
	end)

	t.test("an unmeasured item fails and names what it waits on", function()
		for _, row in rows do
			local r = row.results.timeToFun
			t.expect(not r.ok, `{row.name} time to fun passes without a measurement`)
			t.expect(string.find(r.note, "not measured", 1, true), r.note)
		end
	end)

	t.test("genre benchmark passes only with a benchmark file", function()
		for _, row in rows do
			local has = fs.isFile(`docs/benchmarks/{row.name}.yaml`)
			t.expect(row.results.benchmark.ok == has, `{row.name} benchmark result`)
		end
	end)

	t.test("markdown has a row per template and marks results", function()
		local md =
			Score.markdown({ { name = "demo", results = Score.all("templates")[1].results } })
		t.expect(string.find(md, "| `demo` | FAIL: not measured", 1, true), md)
		t.expect(select(2, string.gsub(md, "\n|", "")) == 3, "header, rule and one row")
	end)

	local function score(key: string, source: string)
		for _, item in Score.ITEMS do
			if item.key == key then
				return item.check("demo", source)
			end
		end
		error(`no bar item {key}`)
	end

	t.test("return hooks need a daily streak, a timed event and an offline reward", function()
		local all = "Framework.DailyStreak\nFramework.LiveEvents\nlocal offlineCoins = 1"
		t.expect(score("hooks", all).ok, score("hooks", all).note)
		local r = score("hooks", "Framework.DailyStreak")
		t.expect(not r.ok and r.note == "lacks LiveEvents, offline", r.note)
		t.expect(
			not score("hooks", "Framework.DailyStreakish\nFramework.LiveEvents\noffline").ok,
			"whole names only"
		)
	end)

	t.test("social pull needs trading, visits, a leaderboard or co-op", function()
		t.expect(score("social", "require(Framework.Visits)").ok)
		t.expect(score("social", "require(ReplicatedStorage.Rpg.Party)").note == "Party")
		t.expect(not score("social", "require(Framework.Economy)").ok)
	end)

	t.test("monetisation reports its wiring but cannot pass before the price ladder", function()
		local r = score("money", "Framework.Monetization Framework.Catalogue")
		t.expect(not r.ok and string.find(r.note, "^wired; price ladder not measured"), r.note)
		t.expect(
			string.find(score("money", "Framework.Monetization").note, "lacks Catalogue", 1, true)
		)
	end)

	t.test("docs/scorecard.md is current and linked from the README", function()
		t.expect(
			fs.isFile("docs/scorecard.md")
				and fs.readFile("docs/scorecard.md") == Score.markdown(rows),
			"docs/scorecard.md is stale: run `lune run tools/scorecard`"
		)
		t.expect(
			string.find(fs.readFile("README.md"), "(docs/scorecard.md)", 1, true),
			"README lacks the scorecard link"
		)
	end)
end
