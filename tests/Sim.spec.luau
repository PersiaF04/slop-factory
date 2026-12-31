local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Engine = require("../tools/sim/engine")
local Sim = require("../tools/sim/sim")
local Pacing = require("../tools/sim/pacing")
local Spec = require("../tools/factory/spec")

-- A toy model: income `rate` per second, one goal per price in `prices`, then nothing left. Each
-- buy multiplies income by `growth` (1.01 by default); the `rebirthAt`-th goal halves it.
local function toy(rate: number, prices: { number }, rebirthAt: number?, growth: number?): any
	return {
		start = function()
			return { balance = 0, bought = 0, rate = rate }
		end,
		income = function(state)
			return state.rate
		end,
		goals = function(state)
			local price = prices[state.bought + 1]
			if not price then
				return {}
			end
			local rebirth = state.bought + 1 == rebirthAt
			return {
				{
					name = `goal {state.bought + 1}`,
					cost = price,
					rebirth = rebirth,
					buy = function(s)
						s.bought += 1
						s.rate = if rebirth then s.rate / 2 else s.rate * (growth or 1.01)
					end,
				},
			}
		end,
	}
end

return function(t)
	local rules = Sim.RULES
	local day = rules.player.sessionsPerDay * rules.player.sessionMinutes * 60

	t.test("a steady curve has no breaks", function()
		local prices = table.create(200, 100)
		local report = Engine.run(toy(1, prices), {}, rules, 1)
		t.expect(
			#Engine.breaks(report, rules) == 0,
			table.concat(Engine.breaks(report, rules), "; ")
		)
	end)

	t.test("a long wait for the next goal is a dead zone", function()
		local wait = rules.deadZoneSeconds + 60
		local breaks = Engine.breaks(Engine.run(toy(1, { 10, wait }), {}, rules, 1), rules)
		t.expect(string.find(breaks[1], "dead zone at 10 s: 35%d s for goal 2"), breaks[1])
		t.expect(
			string.find(breaks[2], "nothing left", 1, true),
			"running out of goals is a dead zone"
		)
	end)

	t.test("a rebirth that never earns back its income fails", function()
		local prices = table.create(400, 10)
		local breaks = Engine.breaks(Engine.run(toy(1, prices, 3, 1), {}, rules, 1), rules)
		t.expect(table.find(breaks, "rebirth 1 does not pay back within one session"), "payback")
	end)

	t.test("income that multiplies past the daily cap is inflation", function()
		local report = {
			deadZones = {},
			paybacks = {},
			dailyIncome = { 10, 10 * rules.maxDailyIncomeGrowth + 1 },
		}
		t.expect(string.find(Engine.breaks(report, rules)[1], "inflation on day 2", 1, true))
	end)

	t.test("the simulator model is deterministic and reaches a first rebirth on day 1", function()
		local text = fs.readFile("games/kite-rush/spec.yaml")
		local a = Sim.spec(text, 7)
		-- Sim.spec memoizes, so `b` re-runs the engine on a fresh parse: a real second
		-- pass whose report must match the cached run's.
		local model = Sim.MODELS[serde.decode("yaml", text).template]
		local spec = assert(Spec.parse(text, "simulator"))
		local b = Engine.run(model, spec, rules, 7)
		local bRebirth
		for _, unlock in b.unlocks do
			if string.find(unlock.goal, "^rebirth") then
				bRebirth = `{math.floor(unlock.at)} s`
				break
			end
		end
		t.expect(#a.unlocks == #b.unlocks and a.firstRebirth == bRebirth)
		local first = tonumber(string.match(a.firstRebirth, "^%d+"))
		t.expect(first and first < day, `rebirth is a session goal: {a.firstRebirth}`)
		local upgrades = 0
		for _, unlock in a.unlocks do
			upgrades += if string.find(unlock.goal, "^Bigger Kite") then 1 else 0
		end
		t.expect(upgrades > 100, "the upgrade track keeps a buy in reach")
	end)

	-- CI gate: every golden game with an economy model keeps the curve rules, except games waiting
	-- on their template's #295 lift; those must still fail, so the list cannot go stale.
	t.test("golden games keep the curve rules", function()
		for _, entry in fs.readDir("games") do
			local path = `games/{entry}/spec.yaml`
			local template = fs.isFile(path) and serde.decode("yaml", fs.readFile(path)).template
			if template and Sim.MODELS[template] then
				local _, breaks = Sim.spec(fs.readFile(path), 7)
				if rules.pendingLift[entry] then
					t.expect(#breaks > 0, `{entry} now passes: drop it from pendingLift`)
				else
					t.expect(#breaks == 0, `{entry}: {table.concat(breaks, "; ")}`)
				end
			end
		end
	end)

	-- Engagement pacing ratchet (#679): a golden game breaks exactly the rules listed for it in
	-- pacingKnown, so a new break fails and a fixed one must come off the list.
	t.test("golden games break no engagement pacing rule beyond pacingKnown", function()
		for _, entry in fs.readDir("games") do
			local path = `games/{entry}/spec.yaml`
			local template = fs.isFile(path) and serde.decode("yaml", fs.readFile(path)).template
			if template and Sim.MODELS[template] then
				local _, _, pacing = Sim.spec(fs.readFile(path), 7)
				local ids = {}
				for _, line in pacing do
					table.insert(ids, (string.match(line, "^([%w_]+):")))
				end
				local known = rules.pacingKnown[entry] or {}
				t.expect(
					table.concat(ids, ",") == table.concat(known, ","),
					`{entry}: {table.concat(pacing, "; ")} (pacingKnown: {table.concat(known, ",")})`
				)
			end
		end
	end)

	t.test("pacing flags slow early unlocks and a first rebirth outside 20-40 min", function()
		local function report(ats: { number }, rebirth: string?)
			local unlocks = {}
			for _, at in ats do
				table.insert(unlocks, { at = at, goal = "g" })
			end
			return { unlocks = unlocks, firstRebirth = rebirth }
		end
		local quick = table.create(60, 0)
		for i = 1, 60 do
			quick[i] = i * 30
		end
		t.expect(#Pacing.check(report(quick, "1500 s"), "simulator") == 0, "every 30 s is fine")
		local slow = Pacing.check(
			report({ 30, 150, 230, 310, 390, 470, 550, 620, 900 }, "600 s"),
			"simulator"
		)
		t.expect(slow[1] == "R03_unlock_gap_first10: 120 s gap from 30 s (limit 90 s)", slow[1])
		t.expect(slow[2] == "R03b_unlock_gap_first30: 280 s gap from 620 s (limit 180 s)", slow[2])
		t.expect(slow[3] == "R08_first_rebirth_time: first rebirth at 10 min (window 20-40 min)")
		local obby = Pacing.check(report(quick, nil), "obby")
		t.expect(#obby == 0, "R08 does not apply to obby: " .. table.concat(obby, "; "))
		local tycoon = Pacing.check(report(quick, nil), "tycoon")
		t.expect(tycoon[1] and string.find(tycoon[1], "no rebirth in the run", 1, true))
	end)

	t.test("idle genres keep every priced track's growth within 1.07-1.15 a copy", function()
		local quick = { unlocks = {}, firstRebirth = "1500 s" }
		for i = 1, 60 do
			quick.unlocks[i] = { at = i * 30, goal = "g" }
		end
		local spec = {
			upgrade = { cost = 25, growth = 1.2 },
			rebirth = { baseCost = 9000, growth = 1.11 },
			levels = { cost = 10, growth = 1.05 },
			growth = { perMinute = 40 }, -- not a priced track
		}
		local lines = Pacing.check(quick, "simulator", spec)
		t.expect(#lines == 2, table.concat(lines, "; "))
		t.expect(lines[1] == "R07_cost_growth: levels grows x1.05 a copy (window 1.07-1.15)")
		t.expect(lines[2] == "R07_cost_growth: upgrade grows x1.2 a copy (window 1.07-1.15)")
		t.expect(#Pacing.check(quick, "defense", spec) == 0, "R07 covers idle genres only")
	end)

	t.test("the CLI prints the report and exits 1 on a broken curve", function()
		-- Kite Rush with the old steep rebirth price (x1.6 a rebirth) breaks the curve.
		local text = fs.readFile("games/kite-rush/spec.yaml")
		local steep, swaps = string.gsub(text, "\n  growth: 1.15\n", "\n  growth: 1.6\n")
		t.expect(swaps == 1, "kite-rush rebirth line changed: update this test")
		fs.writeDir("build")
		local spec = "build/sim-steep.yaml"
		fs.writeFile(spec, steep)
		local week = process.spawn("lune", { "run", "tools/sim", "--", spec, "--days", "7" })
		t.expect(
			week.code == 1 and string.find(week.stdout, "FAIL dead zone", 1, true),
			week.stdout
		)
		local first = process.spawn("lune", { "run", "tools/sim", "--", spec, "--days", "1" })
		t.expect(first.code == 0 and string.find(first.stdout, "in 1 days", 1, true), first.stdout)
		local bad = process.spawn("lune", { "run", "tools/sim", "--", spec, "--days", "x" })
		t.expect(bad.code == 2, "a bad --days prints usage")
	end)
end
