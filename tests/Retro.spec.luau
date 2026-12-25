local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Cli = require("../tools/factory/cli")
local Market = require("../tools/factory/market")
local Retro = require("../tools/factory/retro")

local FIXTURES = "tests/fixtures/retros"

local function example(): any
	return serde.decode("yaml", fs.readFile(`{FIXTURES}/kite-rush.yaml`))
end

return function(t)
	t.test("the example record passes", function()
		local records, errors = Retro.loadAll(FIXTURES)
		t.expect(#errors == 0, table.concat(errors, "\n"))
		t.expect(records["kite-rush"].verdict == "iterate")
	end)

	t.test("every committed retro passes", function()
		local _, errors = Retro.loadAll()
		t.expect(#errors == 0, table.concat(errors, "\n"))
	end)

	t.test("bad fields are named", function()
		local cases = {
			{ "verdict", "maybe", "verdict" },
			{ "d1_retention", 1.5, "d1_retention" },
			{ "drop_step", "Lobby", "drop_step" },
			{ "heat_at_launch", 6, "heat_at_launch" },
			{ "ad_spend_usd", -1, "ad_spend_usd" },
			{ "template", "kart", "template: unknown template kart" },
			{ "d7_retention", 0.5, "d7_retention: is above d1_retention" },
			{ "cost_per_player_usd", nil, "cost_per_player_usd" },
		}
		for _, case in cases do
			local record = example()
			record[case[1]] = case[2]
			local errors = table.concat(Retro.check(record, "kite-rush"), "\n")
			t.expect(string.find(errors, case[3], 1, true) ~= nil, `{case[1]}: {errors}`)
		end
		local errors = Retro.check(example(), "moss-mill")
		t.expect(string.find(errors[1] or "", "does not match the file name", 1, true) ~= nil)
	end)

	t.test("factory retro pulls what analytics has and asks for the rest", function()
		local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
		local answers = {
			launched = "2026-12-01",
			ad_spend_usd = "50",
			cost_per_player_usd = "0.04",
			avg_session_minutes = "11.5",
			drop_step = "FirstUpgrade",
			verdict = "iterate",
			d1_retention = "0.2",
			d7_retention = "0.05",
			robux_per_visit = "0.7",
		}
		local asked = {}
		local function ask(field: string): string?
			table.insert(asked, field)
			return answers[field]
		end
		local pulled = { d1 = 0.25, d7 = 0.08, arpdau = 1.2 }
		local record, errors = Retro.draft(spec, Market.load(), pulled, ask)
		t.expect(#errors == 0, table.concat(errors, "\n"))
		t.expect(record.template == "simulator" and record.heat_at_launch == 3)
		t.expect(record.d7_retention == 0.08 and record.ad_spend_usd == 50, "pulled and typed")
		t.expect(#asked == 6 and not table.find(asked, "d1_retention"), table.concat(asked, ","))
		asked = {}
		local manual = Retro.draft(spec, Market.load(), nil, ask)
		t.expect(#asked == 9 and manual.d1_retention == 0.2, "without a key every number is asked")
		local again = serde.decode("yaml", serde.encode("yaml", manual))
		t.expect(#Retro.check(again, "kite-rush") == 0, "the written YAML reads back valid")
		answers.verdict = "maybe"
		local _, bad = Retro.draft(spec, Market.load(), pulled, ask)
		t.expect(string.find(bad[1] or "", "verdict", 1, true) ~= nil)
	end)

	t.test("factory retro takes a slug and an optional dry run", function()
		local cmd = Cli.parse({ "retro", "kite-rush" }) :: any
		t.expect(cmd.name == "retro" and cmd.spec == "kite-rush" and not cmd.dryRun)
		t.expect((Cli.parse({ "retro", "kite-rush", "--dry-run" }) :: any).dryRun)
		t.expect(Cli.parse({ "retro" }) == nil and Cli.parse({ "retro", "Kite Rush" }) == nil)
		t.expect(Cli.parse({ "retro", "kite-rush", "--write" }) == nil)
	end)
end
