-- Named speed multipliers and the stamina sprint (#590).
local fs = require("@lune/fs")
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
	t.test("Humanoid attributes become named multipliers that stack with the sprint", function()
		local multipliers = Movement.fromAttributes({ SpeedPass12 = 1.5, Speedy = "no", Stage = 3 })
		t.expect(multipliers.Pass12 == 1.5 and multipliers.y == nil and multipliers.Stage == nil)
		multipliers.Sprint = Movement.SPRINT_FACTOR
		t.expect(math.abs(Movement.speed(Movement.BASE_SPEED, multipliers) - 33.6) < 1e-9)
	end)

	t.test("obby sets pass speed as a named multiplier and binds sprint on every device", function()
		local server = fs.readFile("templates/obby/src/server/init.server.luau")
		local client = fs.readFile("templates/obby/src/client/init.client.luau")
		t.expect(not string.find(server, "WalkSpeed = pass", 1, true), "no direct WalkSpeed write")
		t.expect(string.find(server, "`SpeedPass{pass.id}`", 1, true) ~= nil, "pass speed is named")
		t.expect(string.find(server, "Movement.MAX_SPEED", 1, true) ~= nil, "check uses the clamp")
		t.expect(string.find(client, 'Actions.bind(ContextActionService, "Sprint"', 1, true) ~= nil)
		t.expect(string.find(client, "Movement.stamina(", 1, true) ~= nil)
	end)
end
