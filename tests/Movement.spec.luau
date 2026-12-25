-- Named speed multipliers and the stamina sprint (#590).
local Movement = require("../packages/framework/src/Movement")

local function run(state, wants: boolean, seconds: number)
	for _ = 1, math.round(seconds * 10) do
		state = Movement.stamina(state, wants, 0.1)
	end
	return state
end

return function(t)
	t.test("named multipliers stack and removing one restores the other", function()
		local multipliers = { SpeedPass = 1.5, Mud = 0.5 }
		t.expect(Movement.speed(16, multipliers) == 12)
		multipliers.Mud = nil
		t.expect(Movement.speed(16, multipliers) == 24)
		t.expect(Movement.speed(16, {}) == 16)
	end)

	t.test("the clamp holds, and the server check uses it", function()
		t.expect(Movement.speed(16, { A = 10, B = 10 }) == Movement.MAX_SPEED)
		t.expect(Movement.speed(16, { Frozen = -1 }) == 0)
		local o, far = { X = 0, Y = 0, Z = 0 }, { X = Movement.MAX_SPEED + 1, Y = 0, Z = 0 }
		t.expect(not Movement.plausible(o, far, 1, Movement.MAX_SPEED, 0), "faster than the clamp")
	end)

	t.test("stamina drains, stops the sprint at 0 and regenerates after the delay", function()
		local state = run(Movement.fresh(), true, 2)
		t.expect(state.sprinting and math.abs(state.value - 0.5) < 1e-6, `{state.value}`)
		state = run(state, true, 2.1)
		t.expect(state.value == 0 and not state.sprinting, "out of stamina")
		state = run(state, true, 0.2)
		t.expect(not state.sprinting and state.value == 0, "no sprint while the bar is empty")
		state = run(state, false, 0.5)
		t.expect(state.value == 0, "waits the delay before refilling")
		state = run(state, false, 0.9)
		t.expect(state.value > 0 and state.value < Movement.SPRINT.resume, `{state.value}`)
		t.expect(not run(state, true, 0.1).sprinting, "no restart below 20%")
		state = run(state, false, 0.5)
		state = run(state, true, 0.1)
		t.expect(state.sprinting, "resumes above 20%")
	end)
end
