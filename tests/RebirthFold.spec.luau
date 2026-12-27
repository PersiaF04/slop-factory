-- RebirthFold (#1145): the rebirth ceremony's pure rules: only the player's own rebirth plays
-- (never the attribute's first load or a save load), the stamp's words, and beats that fit
-- inside Motion's REBIRTH presets.
local Motion = require("../templates/simulator/src/client/ui/Motion")
local RebirthFold = require("../templates/simulator/src/shared/RebirthFold")

return function(t)
	t.test("rebirth presets are Motion presets with their own names", function()
		for name, p in Motion.REBIRTH do
			t.expect(p.time > 0 and p.time <= 0.5, `{name} runs {p.time} s`)
			t.expect(
				Motion.PRESET[name] == nil
					and Motion.WORLD[name] == nil
					and Motion.HATCH[name] == nil,
				`{name} is unique`
			)
		end
		t.expect(
			Motion.REBIRTH.stamp.from == 1.8 and Motion.REBIRTH.stamp.scale == 1,
			"stamp slams"
		)
	end)

	t.test("the beats run in order, after each preset finishes, under 2.2 s", function()
		local B, R = RebirthFold.BEATS, Motion.REBIRTH
		t.expect(B.fold == 0 and B.stamp >= R.fold.time, "the stamp lands once the halves meet")
		t.expect(B.line > B.stamp and B.unfold > B.line, "line, then unfold")
		t.expect(B.done >= B.unfold + R.unfold.time and B.done <= 2.2, `done at {B.done}`)
		t.expect(RebirthFold.STILL_HOLD >= 1.5, "a still sheet is held long enough to read")
	end)

	t.test("only the player's own rebirth plays", function()
		local play = RebirthFold.shouldPlay
		t.expect(play(2, 3, 10, 12), "asked 2 s ago")
		t.expect(not play(nil, 3, 10, 12), "the attribute's first load")
		t.expect(not play(3, nil, 10, 12), "the attribute cleared")
		t.expect(not play(3, 3, 10, 12) and not play(4, 3, 10, 12), "no climb")
		t.expect(not play(0, 7, nil, 12), "a save load, never asked")
		t.expect(not play(2, 3, 10, 10 + RebirthFold.ASK_WINDOW + 0.1), "asked too long ago")
	end)

	t.test("the plan stamps the new multiplier and names a perk rung", function()
		local plan = RebirthFold.plan({ to = 4, multiplier = "3.5", currency = "Wind" })
		t.expect(plan.rebirths == 4 and plan.kicker == "Rebirth 4!", plan.kicker)
		t.expect(plan.stamp == "x3.5", plan.stamp)
		t.expect(plan.line == "Wind earned x3.5", plan.line)
		t.expect(plan.perk == nil, "no rung reached")
		local rung =
			RebirthFold.plan({ to = 5, multiplier = "4", currency = "Wind", perk = "Gale" })
		t.expect(rung.perk == "New: Gale", tostring(rung.perk))
	end)

	t.test("the newest perk rung a climb reaches", function()
		local config = { rebirth = { perks = { { at = 1 }, { at = 5 }, { at = 10 } } } }
		t.expect(RebirthFold.rung(config, 0, 1).at == 1, "the first rung")
		t.expect(RebirthFold.rung(config, 1, 4) == nil, "between rungs")
		t.expect(RebirthFold.rung(config, 4, 10).at == 10, "a jump past two: the newest")
		t.expect(RebirthFold.rung(config, 10, 11) == nil, "already held")
		t.expect(RebirthFold.rung({ rebirth = {} }, 0, 3) == nil, "no ladder")
	end)
end
