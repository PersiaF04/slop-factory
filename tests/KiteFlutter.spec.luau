-- KiteFlutter (#1217): the sail's shimmer and the tail's wave grow with the wind.
local KiteFlutter = require("../games/kite-rush/shared/KiteFlutter")
local KiteString = require("../templates/simulator/src/shared/KiteString")

return function(t)
	local k = KiteFlutter.TUNING
	local calm = KiteString.TUNING.calm

	-- The largest |pitch|, |yaw| and |wave of bow 3| over a few seconds at `wind`.
	local function peaks(wind: number): (number, number, number)
		local p, y, w = 0, 0, 0
		for i = 0, 400 do
			local pitch, yaw = KiteFlutter.sail(i * 0.01, 7, wind)
			p, y = math.max(p, math.abs(pitch)), math.max(y, math.abs(yaw))
			w = math.max(w, math.abs(KiteFlutter.tail(i * 0.01, 3, 7, wind)))
		end
		return p, y, w
	end

	t.test("a calm kite only ripples, a gale snaps it", function()
		local cp, cy, cw = peaks(calm)
		local gp, gy, gw = peaks(1)
		t.expect(cp > 0 and cy > 0, "even a calm sail ripples")
		t.expect(gp > cp * 2 and gy > cy * 2, "the gale flutters the sail harder")
		t.expect(gp <= math.rad(k.flutter) + 1e-9, "never past the flutter")
		t.expect(gw > cw * 1.4 and gw <= k.tail * k.gale * 3 + 1e-9, "the tail waves wider")
		t.expect(KiteFlutter.CALM == calm, "the calm is KiteString's")
		local bp = peaks(0)
		t.expect(math.abs(bp - cp) < 1e-9, "below calm counts as calm")
	end)

	t.test("the calm tail keeps the old wave, wider down the tail", function()
		for i = 1, 5 do
			local old = math.sin(2 * 4 - i * 0.8 + 3) * 0.6 * i
			t.expect(math.abs(KiteFlutter.tail(2, i, 3, calm) - old) < 1e-9, `bow {i}`)
		end
		t.expect(
			math.abs(KiteFlutter.tail(0.3, 1, 0, 1)) < math.abs(KiteFlutter.tail(0.3, 4, 0, 1))
		)
	end)

	t.test("still under reduced motion", function()
		local pitch, yaw = KiteFlutter.sail(1.3, 2, 1, true)
		t.expect(pitch == 0 and yaw == 0, "the sail holds")
		t.expect(KiteFlutter.tail(1.3, 4, 2, 1, true) == 0, "the tail hangs straight")
	end)
end
