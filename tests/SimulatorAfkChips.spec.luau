-- The AFK island HUD's pure rules (#1190): the rate chip's per-minute figure and the
-- session timer's clock face.
local AfkChips = require("../templates/simulator/src/shared/AfkChips")

return function(t)
	t.test("the rate is whole trains a minute until the visit's cap", function()
		t.expect(AfkChips.perMinute(0.1, 10, 0, 3600) == 60, "0.1/s x 10 x 60 s")
		t.expect(AfkChips.perMinute(0.1, 1, 0, 3600) == 6, "0.1's float drift is forgiven")
		t.expect(AfkChips.perMinute(0.1, 0.05, 0, 3600) == 0, "a fraction floors to 0")
		t.expect(AfkChips.perMinute(0.1, 10, 3599, 3600) == 60, "still paying the last second")
		t.expect(AfkChips.perMinute(0.1, 10, 3600, 3600) == 0, "nothing once the cap is paid")
		t.expect(AfkChips.perMinute(0.1, 0, 0, 3600) == 0, "no gain, no rate")
		t.expect(AfkChips.perMinute(0.1, -5, 0, 3600) == 0, "never negative")
	end)

	t.test("the timer reads m:ss under an hour and h:mm:ss past it", function()
		t.expect(AfkChips.timer(0) == "0:00", "a fresh visit")
		t.expect(AfkChips.timer(65) == "1:05", "minutes and padded seconds")
		t.expect(AfkChips.timer(3599) == "59:59", "the last second under an hour")
		t.expect(AfkChips.timer(3600) == "1:00:00", "an hour")
		t.expect(AfkChips.timer(3725.7) == "1:02:05", "fractions floor")
		t.expect(AfkChips.timer(-3) == "0:00", "never negative")
	end)
end
