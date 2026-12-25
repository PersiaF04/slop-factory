local fs = require("@lune/fs")
local Budget = require("../tools/factory/budget")

local CAPS = { per_game_cap = 50, monthly_cap = 150 }
local MARKET = { genres = { { genre = "obby", heat = 2 }, { genre = "rng", heat = 5 } } }
table.insert(MARKET.genres, { genre = "tame", heat = 5 })

-- "slug template launched spend verdict", as a retro record.
local function retro(line: string)
	local f = string.split(line, " ")
	return {
		slug = f[1],
		template = f[2],
		launched = f[3],
		ad_spend_usd = tonumber(f[4]),
		verdict = f[5],
	}
end

return function(t)
	t.test("factory.yaml sets the default caps; a missing file falls back to them", function()
		local caps, none = Budget.caps(), Budget.caps("build/no-factory.yaml")
		t.expect(caps.per_game_cap == 50 and caps.monthly_cap == 150)
		t.expect(none.per_game_cap == 50 and none.monthly_cap == 150)
	end)

	t.test("warns on a game over the per-game cap and a month over the monthly cap", function()
		local notes = Budget.warnings({
			retro("a obby 2027-01-03 60 iterate"),
			retro("b rng 2027-01-10 50 scale"),
			retro("c tame 2027-01-20 45 kill"),
			retro("d tame 2027-02-01 20 kill"),
		}, CAPS, nil)
		t.expect(#notes == 2, table.concat(notes, "\n"))
		t.expect(notes[1] == "budget: a spent $60 on ads, over the $50 per-game cap", notes[1])
		t.expect(
			notes[2] == "budget: 2027-01 ad spend is $155, over the $150 monthly cap",
			notes[2]
		)
	end)

	t.test("three kills in a row suggest the hottest other genre; a later win resets", function()
		local records = {
			retro("o1 obby 2027-01-01 10 kill"),
			retro("o2 obby 2027-01-08 10 kill"),
			retro("o3 obby 2027-01-15 10 kill"),
			retro("r1 rng 2027-01-02 10 kill"),
			retro("r2 rng 2027-01-09 10 kill"),
			retro("r3 rng 2027-01-16 10 kill"),
			retro("t1 tame 2027-01-03 10 kill"),
			retro("t2 tame 2027-01-10 10 kill"),
			retro("t3 tame 2027-01-17 10 iterate"),
		}
		local notes = Budget.warnings(records, { per_game_cap = 50, monthly_cap = 1000 }, MARKET)
		t.expect(#notes == 2, table.concat(notes, "\n"))
		t.expect(notes[1] == "budget: obby has 3 kills in a row; switch to tame (heat 5)", notes[1])
		t.expect(notes[2] == "budget: rng has 3 kills in a row; switch to tame (heat 5)", notes[2])
		local plain = Budget.warnings({ records[1], records[2], records[3] }, CAPS, nil)
		t.expect(plain[1] == "budget: obby has 3 kills in a row; switch genre", plain[1])
	end)

	t.test("reads valid retros oldest launch first; no folder means no records", function()
		local folder, example =
			"build/test-retros", fs.readFile("tests/fixtures/retros/kite-rush.yaml")
		fs.writeDir(folder)
		fs.writeFile(`{folder}/kite-rush.yaml`, example)
		local early =
			string.gsub(string.gsub(example, "kite%-rush", "kite-dash"), "12%-01", "11-01")
		fs.writeFile(`{folder}/kite-dash.yaml`, early)
		local records = Budget.retros(folder)
		fs.removeDir(folder)
		t.expect(
			#records == 2 and records[1].slug == "kite-dash" and records[2].slug == "kite-rush"
		)
		t.expect(#Budget.retros("build/no-retros") == 0)
	end)
end
