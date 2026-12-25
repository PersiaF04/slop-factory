-- Template scorecard (#295 part 5): every bar item scored for every template, unmeasured
-- items fail, and docs/scorecard.md stays current and linked from the README.
local fs = require("@lune/fs")
local Benchmarks = require("./Benchmarks")
local GameFeel = require("./GameFeel")
local Sim = require("../tools/sim/sim")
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

	-- Templates lifted to the whole #295 bar: every item passes. Only grows.
	local AT_BAR = { "grow", "simulator", "tycoon" }
	t.test("templates at the bar pass every bar item", function()
		for _, name in AT_BAR do
			local row
			for _, r in rows do
				row = if r.name == name then r else row
			end
			t.expect(row, `{name} has no scorecard row`)
			for _, item in Score.ITEMS do
				local r = row.results[item.key]
				t.expect(r.ok, `{name} {item.title}: {r.note}`)
			end
		end
	end)

	-- Templates whose HUD is placed through Slots.luau and fits every screen; only grows.
	local DEVICES_PASS =
		{ "collector", "fighter", "grow", "raise", "rpg", "simulator", "tame", "tycoon" }
	t.test("lifted templates pass devices", function()
		for _, row in rows do
			if table.find(DEVICES_PASS, row.name) then
				t.expect(row.results.devices.ok, `{row.name}: {row.results.devices.note}`)
			end
		end
	end)

	t.test("devices passes only with a Slots.luau whose slots fit every screen", function()
		for _, row in rows do
			local r, hud = row.results.devices, `templates/{row.name}/src/shared/Slots.luau`
			if not fs.isFile(hud) then
				t.expect(
					not r.ok and string.find(r.note, `not measured: no {hud}`, 1, true),
					r.note
				)
			end
		end
		local safe = "gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets\n"
		local hud =
			{ go = { size = { 0.2, 0.08 }, pos = { 0.5, 1 }, anchor = { 0.5, 1 }, tap = true } }
		t.expect(Score.devices(safe, hud).ok, Score.devices(safe, hud).note)
		local raw = Score.devices(safe .. "b.Position = UDim2.fromScale(0.5, 0.5)", hud)
		t.expect(
			not raw.ok
				and string.find(raw.note, "line 2: place it through a Slots.luau slot", 1, true),
			raw.note
		)
		local small =
			{ go = { size = { 0.05, 0.05 }, pos = { 0, 0 }, anchor = { 0, 0 }, tap = true } }
		local tiny = Score.devices(safe, small)
		t.expect(
			not tiny.ok and string.find(tiny.note, "phone go: touch target", 1, true),
			tiny.note
		)
		local offset = Score.devices(safe .. "b.Size = UDim2.fromOffset(40, 40)", hud)
		t.expect(not offset.ok and string.find(offset.note, "Offset only", 1, true), offset.note)
	end)

	t.test("time to fun and session goals come from the new-player bot", function()
		for _, row in rows do
			local fun, goals = row.results.timeToFun, row.results.goals
			if not fs.isFile(`tests/playtest/{row.name}.luau`) then
				t.expect(
					not fun.ok and string.find(fun.note, "no tests/playtest", 1, true),
					fun.note
				)
				t.expect(not goals.ok, `{row.name} goals pass with no bot`)
			else
				t.expect(fun.ok or string.find(fun.note, "^first "), fun.note)
				t.expect(goals.ok or string.find(goals.note, "^no next goal"), goals.note)
			end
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
		t.expect(not r.ok and r.note == "lacks LiveEvents/LiveOps, offline", r.note)
		local live = score("hooks", "Framework.LiveOps\nlocal offlineCoins = 1")
		t.expect(live.ok, `LiveOps runs the streak and events: {live.note}`)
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

	t.test(
		"monetisation needs the wiring and every pass and product on the price ladder",
		function()
			t.expect(
				string.find(
					score("money", "Framework.Monetization").note,
					"lacks Catalogue",
					1,
					true
				)
			)
			local off = Score.offLadder({
				passes = { { name = "Fast", price = 199 }, { name = "Odd", price = 150 } },
				products = { { name = "Free" } },
			})
			t.expect(
				#off == 2 and off[2] == "Odd at R$150 is off the R$25/49/99/199/499/999 ladder",
				off[2]
			)
			t.expect(off[1] == "Free has no price", off[1])
			t.expect(#Score.offLadder({ passes = { { name = "A", price = 499 } } }) == 0)
			for _, row in rows do
				local r, golden = row.results.money, Score.golden(row.name)
				t.expect(not r.ok or string.find(r.note, "priced on the ladder", 1, true), r.note)
				t.expect(golden or not r.ok, `{row.name} prices with no golden game`)
			end
		end
	)

	t.test("progression curve runs the economy sim on the golden game", function()
		for _, row in rows do
			local golden, r = Score.golden(row.name), row.results.curve
			if Sim.MODELS[row.name] and golden then
				local _, breaks = Sim.spec(fs.readFile(`games/{golden}/spec.yaml`), 7)
				t.expect(r.ok == (#breaks == 0) and string.find(r.note, golden, 1, true), r.note)
			else
				t.expect(not r.ok and string.find(r.note, "not measured", 1, true), r.note)
			end
		end
		t.expect(Score.golden("simulator") == "kite-rush" and Score.golden("nope") == nil)
	end)

	t.test("game feel names actions without feedback and needs funny fails in play", function()
		for _, row in rows do
			local gaps = GameFeel.missing(GameFeel.client(row.name), GameFeel.CORE[row.name])
			local r = row.results.feel
			local played = string.match(r.note, "and (%d+) funny fails have feedback")
			t.expect(r.ok == (played ~= nil and #gaps == 0), `{row.name}: {r.note}`)
			t.expect(#gaps == 0 or string.find(r.note, gaps[1], 1, true), r.note)
		end
		-- The tycoon bot jams an unaffordable pad, as the server does, and the client wobbles it.
		local tycoon
		for _, row in rows do
			tycoon = if row.name == "tycoon" then row else tycoon
		end
		t.expect(tycoon and tycoon.results.feel.ok, tycoon and tycoon.results.feel.note)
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
