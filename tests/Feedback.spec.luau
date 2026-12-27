local Accessibility = require("../packages/framework/src/Accessibility")
local Feedback = require("../packages/framework/src/Feedback")

return function(t)
	t.test("number pops read short", function()
		t.expect(Feedback.short(5) == "+5" and Feedback.short(-30) == "-30")
		t.expect(Feedback.short(1240) == "+1.2K", Feedback.short(1240))
		t.expect(Feedback.short(2000000) == "+2M" and Feedback.short(345000) == "+345K")
	end)

	t.test("every kind has sound, particles and a punch or tween", function()
		for kind in Feedback.PRESETS do
			local plan = Feedback.plan(kind, 10)
			t.expect(plan.sound ~= "" and plan.particles > 0, kind)
			t.expect(plan.punch > 0 or plan.tween > 0, kind)
			t.expect(plan.pop and plan.pop.text == "+10", kind)
		end
		t.expect(Feedback.plan("tap").pop == nil, "no amount, no pop")
	end)

	t.test("bigger gains and wows pop bigger, capped", function()
		local small, big = Feedback.plan("reward", 10), Feedback.plan("reward", 1e9)
		t.expect((big.pop :: any).scale > (small.pop :: any).scale)
		t.expect((Feedback.plan("wow", 1e30).pop :: any).scale <= 2.5)
		t.expect(Feedback.plan("wow").punch > Feedback.plan("reward").punch)
	end)

	t.test("reduced motion and low-end devices calm it down", function()
		local calm = Accessibility.defaults()
		calm.reducedMotion = true
		local plan = Feedback.plan("wow", 5, calm)
		t.expect(plan.punch == 0 and plan.tween == 0 and plan.particles == 40)
		local low = Feedback.plan("wow", 5, nil, true)
		t.expect(low.punch == 0 and low.particles == 10 and low.sound ~= "")
	end)

	t.test("a template's route gates the punch and bounce with its motion (#1146)", function()
		local on = true
		Feedback.use({
			particles = function()
				return 0
			end,
			enabled = function()
				return on
			end,
		})
		local full = Feedback.plan("wow", 5)
		on = false
		local gated = Feedback.plan("wow", 5)
		Feedback.use(nil)
		t.expect(full.punch > 0 and full.tween > 0, "motion on: the full kick")
		t.expect(gated.punch == 0 and gated.tween == 0, "Lite or reduced: still")
		t.expect(gated.pop ~= nil and gated.sound ~= "", "the number and sound stay")
		t.expect(Feedback.plan("wow", 5).punch > 0, "unrouted again")
	end)
end
