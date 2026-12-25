-- Spring solver: the three damping cases, stability under a huge dt, composition
-- (one step equals many), and the closed form checked against sample values.
local Spring = require("../packages/framework/src/Spring")

return function(t)
	t.test("bad damping or frequency is rejected", function()
		t.expect(not pcall(Spring.new, 0, -0.1, 2), "damping < 0")
		t.expect(not pcall(Spring.new, 0, 1, 0), "frequency 0")
		t.expect(not pcall(Spring.new, 0, 1, -1), "frequency < 0")
		t.expect(pcall(Spring.new, 0, 0, 2), "damping 0 (undamped) is allowed")
	end)

	t.test("critically damped never overshoots and settles", function()
		local s = Spring.new(0, 1, 1)
		for i = 1, 600 do
			Spring.step(s, 10, 1 / 60)
			t.expect(s.position <= 10 + 1e-9, `overshot at step {i}: {s.position}`)
		end
		t.expect(Spring.settled(s, 10, 1e-2), `position {s.position}, velocity {s.velocity}`)
	end)

	t.test("damping 0.5 overshoots and then settles", function()
		local s = Spring.new(0, 0.5, 1)
		local overshot = false
		for _ = 1, 1200 do
			Spring.step(s, 10, 1 / 60)
			overshot = overshot or s.position > 10
		end
		t.expect(overshot, "an underdamped spring must overshoot")
		t.expect(Spring.settled(s, 10, 1e-3), `position {s.position}, velocity {s.velocity}`)
	end)

	t.test("one dt = 10 step lands on the target, not in orbit", function()
		for _, d in { 0.5, 1, 2 } do
			local s = Spring.new(0, d, 1)
			Spring.step(s, 10, 10)
			t.expect(math.abs(s.position - 10) < 1e-3, `d={d}: position {s.position}`)
			t.expect(math.abs(s.velocity) < 1e-3, `d={d}: velocity {s.velocity}`)
		end
	end)

	t.test("one step equals the same time in small steps (closed form composes)", function()
		local a, b = Spring.new(0, 0.7, 2), Spring.new(0, 0.7, 2)
		Spring.step(a, 5, 0.7)
		for _ = 1, 700 do
			Spring.step(b, 5, 0.001)
		end
		t.expect(math.abs(a.position - b.position) < 1e-6, `{a.position} vs {b.position}`)
		t.expect(math.abs(a.velocity - b.velocity) < 1e-6, `{a.velocity} vs {b.velocity}`)
	end)

	t.test("matches the closed form at sample times", function()
		-- Critically damped from rest: y(t) = y0 (1 + w t) e^{-w t}, y0 = position - target.
		local w = 2 * math.pi * 1.5
		for _, dt in { 0.1, 0.33, 0.9 } do
			local s = Spring.new(0, 1, 1.5)
			Spring.step(s, 10, dt)
			local y = -10 * (1 + w * dt) * math.exp(-w * dt)
			t.expect(
				math.abs(s.position - (10 + y)) < 1e-9,
				`dt={dt}: {s.position} vs {10 + y}`
			)
		end
	end)
end
