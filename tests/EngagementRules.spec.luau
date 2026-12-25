local Engagement = require("../tools/sim/engagement")

return function(t)
	local rules = Engagement.load()

	t.test("the report's engagement_rules block loads with ids, checks and tiers", function()
		t.expect(rules.version == 1 and #rules.rules >= 30, `{#rules.rules} rules`)
		local seen = {}
		for _, rule in rules.rules do
			t.expect(not seen[rule.id], `duplicate {rule.id}`)
			seen[rule.id] = true
			t.expect(table.find({ "sim", "telemetry", "lint" }, rule.check), rule.id)
			t.expect(table.find({ "E", "P", "H" }, rule.tier), rule.id)
			t.expect(#rule.applies_to > 0, `{rule.id} applies to no genre`)
		end
	end)

	t.test("rules read the report's numbers, aliases included", function()
		local gap = Engagement.rule(rules, "R03_unlock_gap_first10")
		t.expect(gap.op == "<=" and gap.threshold == 90 and #gap.applies_to == 11)
		local rebirth = Engagement.rule(rules, "R08_first_rebirth_time")
		t.expect(rebirth.threshold[1] == 20 and rebirth.threshold[2] == 40)
		t.expect(rules.kpi_targets.d1.ship == 0.13)
		t.expect(Engagement.rule(rules, "R99_missing") == nil)
	end)

	t.test("rules filter by template and check, mapping the report's genre keys", function()
		local ids = {}
		for _, rule in Engagement.forGenre(rules, "fighter", "sim") do
			ids[rule.id] = true
		end
		t.expect(ids.R08_first_rebirth_time and ids.R01_first_reward, "anime_fighter rules")
		t.expect(not ids.R01b_first_purchase, "first purchase skips anime_fighter")
		t.expect(#Engagement.forGenre(rules, "defense", "sim") > 0, "tower_defence rules")
	end)

	t.test("a report without the block fails loudly", function()
		local ok, err = pcall(Engagement.parse, "# no rules here")
		t.expect(not ok and string.find(tostring(err), "no engagement_rules", 1, true))
	end)
end
