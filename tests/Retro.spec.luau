local fs = require("@lune/fs")
local serde = require("@lune/serde")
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
			{ "factory_change", nil, "factory_change" },
			{ "factory_change", {}, "factory_change" },
		}
		for _, case in cases do
			local record = example()
			record[case[1]] = case[2]
			local errors = table.concat(Retro.check(record, "kite-rush"), "\n")
			t.expect(string.find(errors, case[3], 1, true) ~= nil, `{case[1]}: {errors}`)
		end
		local function change(target: string, text: string, ref: string): string
			local record = example()
			record.factory_change = { { target = target, change = text, ref = ref } }
			return table.concat(Retro.check(record, "kite-rush"), "\n")
		end
		local fine = "Raise the first wow bar for every simulator"
		for _, target in { "bar", "docs/market/market.yaml", "docs/benchmarks/rpg.yaml" } do
			t.expect(change(target, fine, "#295") == "", target)
		end
		for _, target in { "games/kite-rush", "templates/kart", "docs/benchmarks/kart.yaml" } do
			local found = change(target, fine, "#295")
			t.expect(string.find(found, `factory_change[1].target: {target}`, 1, true), found)
		end
		t.expect(
			string.find(change("bar", "tweak", "#295"), "factory_change", 1, true),
			"too short"
		)
		t.expect(string.find(change("bar", fine, "295"), "ref", 1, true), "a ref is #N")
		local errors = Retro.check(example(), "moss-mill")
		t.expect(string.find(errors[1] or "", "does not match the file name", 1, true) ~= nil)
	end)
end
