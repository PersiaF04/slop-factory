-- ComboMeter (#1203): the combo counter's heat, punch, milestone, timer and break rules, all
-- pure display over the server's Momentum combo.
local ComboMeter = require("../templates/simulator/src/shared/ComboMeter")
local Theme = require("../templates/simulator/src/shared/Theme")
local Rules = require("../templates/simulator/src/shared/Rules")

return function(t)
	local max = Rules.COMBO.max

	t.test("the meter shows from combo 2 and reads its multiplier", function()
		t.expect(not ComboMeter.shown(nil) and not ComboMeter.shown(1), "no streak, no meter")
		t.expect(ComboMeter.shown(2), "two taps show it")
		t.expect(ComboMeter.text(12) == "x12" and ComboMeter.text(nil) == "x1", "the text")
		t.expect(ComboMeter.text(3.7) == "x3", "whole levels only")
	end)

	t.test("the face heats across Theme tokens from sky to gold", function()
		t.expect(ComboMeter.heat(Theme.base, 1, max) == Theme.base.sky, "cool at the start")
		t.expect(ComboMeter.heat(Theme.base, max, max) == Theme.base.premium, "gold at the cap")
		t.expect(ComboMeter.heat(Theme.base, max + 5, max) == Theme.base.premium, "clamped")
		local stops = #ComboMeter.HEAT - 1
		local third = 1 + (max - 1) / stops
		t.expect(ComboMeter.heat(Theme.base, third, max) == Theme.base.accent, "accent a third in")
		for _, token in ComboMeter.HEAT do
			t.expect((Theme.base :: any)[token] ~= nil, `{token} is a token`)
		end
		local event = Theme.event(Theme.base, "#ff6fae")
		local mid = ComboMeter.heat(event, third, max)
		t.expect(mid == event.accent, `an event's accent heats the meter: {mid}`)
		t.expect(ComboMeter.heat(Theme.base, 2, 1) == Theme.base.sky, "a one-level combo is safe")
	end)

	t.test("each step punches harder as the combo climbs", function()
		local p = ComboMeter.PUNCH
		t.expect(ComboMeter.punch(1, max) == p.low and ComboMeter.punch(max, max) == p.high, "ends")
		t.expect(ComboMeter.punch(8, max) > ComboMeter.punch(4, max), "it grows")
		t.expect(p.low > 1 and p.high <= 1.4, "a punch, never a jump off the HUD")
	end)

	t.test("rises, milestones, the cap, holds and breaks", function()
		t.expect(ComboMeter.step(1, 2, max) == "rise", "a rise")
		t.expect(ComboMeter.step(4, 5, max) == "milestone", "every 5th shakes")
		t.expect(ComboMeter.step(9, 10, max) == "milestone", "and the 10th")
		t.expect(ComboMeter.step(max - 1, max, max) == "cap", "the cap")
		t.expect(ComboMeter.step(max, max, max) == "hold", "a tap at the cap holds")
		t.expect(ComboMeter.step(7, 1, max) == "break", "a live streak breaks")
		t.expect(
			ComboMeter.step(1, 1, max) == "none" and ComboMeter.step(nil, nil, max) == "none",
			"idle"
		)
	end)

	t.test("the timer ring leaves room for the tap's trip to the server", function()
		local w = Rules.COMBO.window
		t.expect(ComboMeter.window(w, nil) == w, "no ping, the full window")
		t.expect(math.abs(ComboMeter.window(w, 0.1) - (w - 0.1)) < 1e-9, "less the round trip")
		t.expect(ComboMeter.window(w, 3) == w - ComboMeter.SLACK, "a lag spike is capped")
		t.expect(ComboMeter.window(w, -1) == w and ComboMeter.window(0.1, 0.2) == 0, "clamped")
	end)

	t.test("the ring drains back the way it fills", function()
		local r, l = ComboMeter.ring(1)
		t.expect(r == 180 and l == 360, `full {r} {l}`)
		r, l = ComboMeter.ring(0.5)
		t.expect(r == 180 and l == 180, `half {r} {l}`)
		r, l = ComboMeter.ring(0)
		t.expect(r == 0 and l == 180, `empty {r} {l}`)
		r, l = ComboMeter.ring(-2)
		t.expect(r == 0 and l == 180, "clamped")
	end)
end
