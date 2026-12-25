-- World behaviour maths (#777): launcher arcs land on their target under gravity, flight
-- time stays readable, and ambience values cycle and wrap inside bounds. Pure functions;
-- the server and client binders that apply them are tested separately.
local Arc = require("../packages/framework/src/world/Arc")
local Ambience = require("../packages/framework/src/world/Ambience")

return function(t)
	t.test("the launch arc lands exactly on its target", function()
		local from, to = { X = 0, Y = 10, Z = 0 }, { X = 30, Y = 4, Z = -12 }
		local seconds = Arc.flightSeconds(from, to)
		local v = Arc.launchVelocity(from, to, seconds)
		local landed = Arc.position(from, v, seconds)
		t.expect(math.abs(landed.X - 30) < 1e-6 and math.abs(landed.Y - 4) < 1e-6)
		t.expect(math.abs(landed.Z + 12) < 1e-6, `{landed.Z} ~= -12`)
		t.expect(Arc.lands(landed, to, 4), "a landing inside the target radius counts")
		t.expect(not Arc.lands({ X = 0, Y = 10, Z = 0 }, to, 4), "interference does not")
	end)

	t.test("flight time is distance-scaled and clamped", function()
		local origin = { X = 0, Y = 0, Z = 0 }
		local near = Arc.flightSeconds(origin, { X = 4, Y = -2, Z = 0 })
		local far = Arc.flightSeconds(origin, { X = 500, Y = 0, Z = 0 })
		t.expect(near == 0.8, `a short hop floors at 0.8 s, got {near}`)
		t.expect(far == 3, `a long fling caps at 3 s, got {far}`)
		local level = Arc.flightSeconds(origin, { X = 60, Y = 0, Z = 0 })
		local climb = Arc.flightSeconds(origin, { X = 60, Y = 40, Z = 0 })
		t.expect(climb > level, "climbing buys a little air time")
	end)

	t.test("drift wraps inside the bounds box", function()
		t.expect(Ambience.wrap(105, 0, 100) == 5, "past the edge re-enters opposite")
		t.expect(Ambience.wrap(-3, 0, 100) == 97, "underflow wraps the other way")
		t.expect(Ambience.wrap(9, 4, 4) == 4, "a degenerate box holds still")
		local pos = Ambience.drift(
			{ X = 98, Y = 40, Z = 0 },
			{ X = 10, Y = 0, Z = 0 },
			0.5,
			{ X = 0, Y = 30, Z = -50 },
			{ X = 100, Y = 50, Z = 50 }
		)
		t.expect(pos.X == 3 and pos.Y == 40 and pos.Z == 0, `{pos.X},{pos.Y},{pos.Z}`)
	end)

	t.test("sway, spin, bob and pulse stay inside their cycles", function()
		t.expect(math.abs(Ambience.sway(0, 0.25, 10, 2) - 10 * math.sin(0.5)) < 1e-9)
		t.expect(Ambience.spin(30, 10, 40) == 70, "spin wraps to [0, 360)")
		t.expect(Ambience.bob(1, 2, 3, 4) == Ambience.sway(1, 2, 3, 4), "bob is a sway on Y")
		local mid = Ambience.pulse(0, math.pi / 2, 0.2, 0.8, 1)
		t.expect(math.abs(mid - 0.8) < 1e-9, "pulse peaks at high")
		t.expect(Ambience.pulse(0, 0, 0.2, 0.8, 1) == 0.5, "pulse starts mid-range")
	end)
end
