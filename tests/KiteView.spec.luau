-- Kite views (#1170): the Settings modes and the auto-fade maths.
local KiteView = require("../templates/simulator/src/shared/KiteView")

local function v(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

return function(t)
	t.test("both cycle Show, Faded, Hide; bad saves read as Show", function()
		t.expect(
			KiteView.next("show", false) == "faded" and KiteView.next("faded", false) == "hide"
		)
		t.expect(KiteView.next("hide", false) == "show")
		-- Persia, 12-27: your own kite (and critters) may hide too, still equipped.
		t.expect(KiteView.next("show", true) == "faded" and KiteView.next("faded", true) == "hide")
		t.expect(KiteView.mode("hide", true) == "hide" and KiteView.mode("gone", true) == "show")
		t.expect(KiteView.mode(nil, false) == "show" and KiteView.mode(3, false) == "show")
		t.expect(KiteView.label("hide", false) == "Other kites: Hide")
		t.expect(KiteView.label(nil, true) == "My kite: Show")
	end)

	t.test("a kite on the sight line between the camera and you is in the way", function()
		local eye, look, you = v(0, 20, 80), v(0, 0, -1), v(0, 0, 0) -- far: not crowding
		t.expect(KiteView.blocks(eye, look, you, v(0, 10, 40), 2), "on the line")
		t.expect(KiteView.blocks(eye, look, you, v(3, 10, 40), 2), "its radius overlaps")
		t.expect(not KiteView.blocks(eye, look, you, v(8, 10, 40), 2), "off to the side")
		t.expect(not KiteView.blocks(eye, look, you, v(0, 0, -30), 2), "beyond you")
		t.expect(not KiteView.blocks(eye, look, you, v(0, 20, 110), 2), "behind the camera")
	end)

	t.test(
		"a kite in front of the camera and close crowds the view; far away it doesn't",
		function()
			local eye, look, you = v(0, 0, 0), v(0, 0, -1), v(0, -5, -15)
			t.expect(
				KiteView.blocks(eye, look, you, v(10, 12, -10), 3),
				"near the top of the screen"
			)
			t.expect(not KiteView.blocks(eye, look, you, v(30, 40, -60), 3), "framing the sky")
			t.expect(not KiteView.blocks(eye, look, you, v(0, 0, 5), 1), "behind the camera")
			t.expect(not KiteView.blocks(eye, look, eye, v(30, 30, 30), 1), "camera on you")
		end
	)

	t.test("the goal: the mode's floor, and at least the fade while in the way", function()
		local fade = KiteView.TUNING.fade
		t.expect(fade >= 0.7 and fade <= 0.8, "about 0.75")
		t.expect(KiteView.goal("show", false) == 0 and KiteView.goal("show", true) == fade)
		t.expect(KiteView.goal("faded", false) == fade and KiteView.goal("faded", true) == fade)
		t.expect(KiteView.goal("hide", false) == 1 and KiteView.goal("hide", true) == 1)
	end)

	t.test("it eases toward the goal, never past it; reduced motion swaps at once", function()
		local rate = KiteView.TUNING.rate
		t.expect(math.abs(KiteView.step(0, 0.75, 0.1, false) - 0.1 * rate) < 1e-9)
		t.expect(KiteView.step(0.7, 0.75, 1, false) == 0.75, "lands on the goal")
		t.expect(KiteView.step(0.75, 0, 1, false) == 0, "fades back in")
		t.expect(KiteView.step(0, 0.75, 0, true) == 0.75 and KiteView.step(1, 0, 0, true) == 0)
		t.expect(KiteView.step(0.5, 0.75, -1, false) == 0.5, "no negative frame")
	end)
end
