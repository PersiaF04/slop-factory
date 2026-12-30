-- Timed pads (#1756 playtest): a few Sky Obby steps blink on a fair, phone-friendly cycle.
local ObbyBlink = require("../templates/simulator/src/server/ObbyBlink")
local ObbyWorld = require("../templates/simulator/src/server/ObbyWorld")

return function(t)
	t.test("each timed step waits past a rim, in the course's upper half", function()
		t.expect(#ObbyBlink.STEPS >= 3, "a few timed pads")
		for _, k in ObbyBlink.STEPS do
			t.expect((k - 1) % ObbyWorld.CHECK_EVERY == 0, `Step{k} follows a rimmed checkpoint`)
			t.expect(
				k > ObbyWorld.STEPS / 2 and k < ObbyWorld.STEPS,
				`Step{k} is late, not the top`
			)
		end
		t.expect(ObbyBlink.state(1, 0) == "on" and ObbyBlink.state(21, 3) == "on", "others stay")
	end)

	t.test("solid long enough to land and leave, always warned before it drops", function()
		-- a default jump's airtime is ~0.5 s: the clear window fits a hop on and a hop off
		t.expect(ObbyBlink.ON - ObbyBlink.WARN >= 1.5 and ObbyBlink.OFF <= 1.5)
		for _, k in ObbyBlink.STEPS do
			local last, on, off, run, most = ObbyBlink.state(k, 0), 0, 0, 0, 0
			for i = 1, 400 do -- 40 s at the server loop's 0.1 s
				local s = ObbyBlink.state(k, i / 10)
				t.expect(not (s == "off" and last == "on"), `Step{k} drops without the warn`)
				on += if s == "off" then 0 else 1
				off += if s == "off" then 1 else 0
				run = if s == "off" then run + 1 else 0
				most = math.max(most, run)
				last = s
			end
			t.expect(on > off * 2 and off > 0, `Step{k} solid {on}, gone {off}`)
			t.expect(most <= math.ceil(ObbyBlink.OFF * 10), `Step{k} gone {most / 10} s at most`)
		end
		local t0 = 1.0 -- the pads are out of phase, so they don't all drop at once
		t.expect(
			ObbyBlink.state(13, t0) ~= ObbyBlink.state(16, t0)
				or ObbyBlink.state(16, t0) ~= ObbyBlink.state(19, t0)
		)
	end)

	t.test("a gone pad holds no one and takes no checkpoint touch", function()
		local part = { CanCollide = true, CanTouch = true, Transparency = 0 }
		ObbyBlink.apply(part, "off")
		t.expect(not part.CanCollide and not part.CanTouch and part.Transparency > 0.5)
		ObbyBlink.apply(part, "warn")
		t.expect(part.CanCollide and part.CanTouch and part.Transparency > 0, "the tell")
		ObbyBlink.apply(part, "on")
		t.expect(part.CanCollide and part.Transparency == 0)
	end)
end
