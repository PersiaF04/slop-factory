-- Juice (#1756 C6): one kit for hit-stop, slow-mo, named shakes and punches, combo pitch.
local Juice = require("../templates/simulator/src/client/Juice")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

local function kit(enabled: boolean)
	local real, calls = 0, {}
	local juice = Juice.new({
		motion = {
			enabled = function()
				return enabled
			end,
		},
		camera = {
			shake = function(d)
				table.insert(calls, { "shake", d })
			end,
			punch = function(d)
				table.insert(calls, { "punch", d })
			end,
		},
		sfx = {
			play = function(cue, speed)
				table.insert(calls, { cue, speed })
			end,
		},
		clock = function()
			return real
		end,
	})
	return juice, calls, function(t: number)
		real = t
	end
end

return function(t)
	t.test("hit-stop holds the game clock, capped, and slow-mo slows it", function()
		local juice, _, set = kit(true)
		set(1)
		t.expect(near(juice.now(), 1), "real time passes")
		juice.hitStop(0.5) -- capped at MAX_STOP
		set(2)
		t.expect(near(juice.now(), 2 - Juice.MAX_STOP), "the stop only holds MAX_STOP")
		juice.slowmo(0.5, 1)
		set(4)
		t.expect(near(juice.now(), 1.8 + 0.5 + 1), "half speed for a second, then real time")
		local still, _, set2 = kit(false)
		still.hitStop(0.1)
		still.slowmo(0.2, 1)
		set2(1)
		t.expect(near(still.now(), 1), "reduced motion keeps real time")
	end)

	t.test("impacts shake and punch by name, and the combo pitch climbs to a cap", function()
		local juice, calls = kit(true)
		juice.impact("boss")
		t.expect(calls[1][1] == "shake" and calls[1][2] == Juice.SHAKE.boss, "the boss shake")
		t.expect(calls[2][1] == "punch" and calls[2][2] == Juice.PUNCH.boss, "and its punch")
		juice.impact("hit")
		t.expect(#calls == 3, "a plain hit only shakes")
		juice.sound("ringChime", 3)
		t.expect(near(calls[4][2], 1.12), "three steps up")
		t.expect(near(Juice.pitch(99), 1 + Juice.COMBO_CAP * Juice.COMBO_STEP), "capped")
		t.expect(Juice.pitch(nil) == 1, "no combo plays at 1")
	end)
end
