-- Rebirth perks ladder (#976): milestone totals stack, the title rotates on `every`,
-- `next` finds the following milestone, and bad spec entries fail validation.
local RebirthPerks = require("../templates/simulator/src/shared/RebirthPerks")

local function spec(): { perks: { any } }
	return {
		perks = {
			{ at = 1, slot = 1 },
			{ at = 3, autoTrain = 0.5 },
			{ at = 15, slot = 1 },
			{ at = 50, golden = 2 },
			{ at = 100, title = "Cosmic Rebirth" },
			{ every = 50, after = 100, titles = { "Breeze Lord", "Wind Emperor" } },
		},
	}
end

return function(t)
	t.test("milestones stack: slots add up, golden multiplies, latest title wins", function()
		local total = RebirthPerks.at(spec(), 15)
		t.expect(total.slot == 2 and total.autoTrain == 0.5 and total.golden == 1)
		local rich = RebirthPerks.at(spec(), 100)
		t.expect(rich.slot == 2 and rich.golden == 2 and rich.title == "Cosmic Rebirth")
	end)

	t.test("below a milestone its perk is off; an empty ladder gives defaults", function()
		local none = RebirthPerks.at(spec(), 0)
		t.expect(
			none.slot == 0
				and none.autoTrain == 0
				and none.luck == 0
				and none.trail == false
				and none.spin == 0
				and none.golden == 1
				and none.title == nil
		)
		t.expect(RebirthPerks.at({}, 50).slot == 0)
	end)

	t.test("the every list rotates titles past its `after` point", function()
		t.expect(RebirthPerks.at(spec(), 149).title == "Cosmic Rebirth")
		t.expect(RebirthPerks.at(spec(), 150).title == "Breeze Lord")
		t.expect(RebirthPerks.at(spec(), 200).title == "Wind Emperor")
		t.expect(RebirthPerks.at(spec(), 250).title == "Breeze Lord")
	end)

	t.test("next returns the following milestone, then nil when the ladder is done", function()
		local at, perk = RebirthPerks.next(spec(), 0)
		t.expect(at == 1 and (perk :: any).slot == 1)
		t.expect(select(1, RebirthPerks.next(spec(), 15)) == 50)
		t.expect(RebirthPerks.next(spec(), 100) == nil)
	end)

	t.test("validate flags entries with no trigger, no effect, or unknown keys", function()
		local errors = table.concat(
			RebirthPerks.validate({
				{ slot = 1 },
				{ at = 0, slot = 1 },
				{ at = 5 },
				{ every = 50 },
				{ at = 3, bogus = true },
			}),
			"; "
		)
		for _, want in
			{
				"at or every",
				"positive integer",
				"at least one effect",
				"non-empty list",
				"unknown effect",
			}
		do
			t.expect(string.find(errors, want, 1, true) ~= nil, want)
		end
		t.expect(#RebirthPerks.validate(spec().perks) == 0)
	end)
end
