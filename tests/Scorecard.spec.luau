-- Template scorecard (#295 part 5): every bar item scored for every template, unmeasured
-- items fail, and docs/scorecard.md stays current and linked from the README.
local fs = require("@lune/fs")
local Benchmarks = require("./Benchmarks")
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

	t.test("genre benchmark passes only with every mechanic covered, no gaps", function()
		for _, row in rows do
			local file = fs.isFile(`docs/benchmarks/{row.name}.yaml`)
			local cover = file and Benchmarks.coverage(row.name)
			local full = cover and #cover.gaps == 0 and #cover.missing == 0
			t.expect(
				row.results.benchmark.ok == (full == true),
				`{row.name}: {row.results.benchmark.note}`
			)
			for _, gap in cover and cover.gaps or {} do
				t.expect(
					string.find(row.results.benchmark.note, gap, 1, true),
					`{row.name} hides gap {gap}`
				)
			end
		end
	end)

	-- Same columns and a row per template; cell results move with every template lift, so
	-- exact content is not gated (parallel lifts would turn main red).
	t.test("docs/scorecard.md has every bar item and template, linked from the README", function()
		local doc = fs.isFile("docs/scorecard.md") and fs.readFile("docs/scorecard.md") or ""
		local fresh = Score.markdown(rows)
		t.expect(
			string.match(doc, "\n(| Template[^\n]*)") == string.match(fresh, "\n(| Template[^\n]*)"),
			"run `lune run tools/scorecard`"
		)
		for _, row in rows do
			t.expect(
				string.find(doc, `| \`{row.name}\` |`, 1, true),
				`docs/scorecard.md lacks {row.name}`
			)
		end
		t.expect(
			string.find(fs.readFile("README.md"), "(docs/scorecard.md)", 1, true),
			"README lacks the scorecard link"
		)
	end)
end
