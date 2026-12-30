-- UiRaceTrackOfDay (#1756): the day-deterministic lobby banner pick that stubs the
-- RaceTrackGen API — same day, same track; consecutive days rotate the roster.
local TrackOfDay = require("../templates/simulator/src/shared/RaceTrackOfDay")
local RaceTracks = require("../templates/simulator/src/shared/RaceTracks")

return function(t)
	t.test("same day picks the same track; consecutive days rotate every track", function()
		local day =
			{ year = 2026, month = 1, day = 5, yday = 5, wday = 2, hour = 12, min = 0, sec = 0 }
		local a, b = TrackOfDay.pick(day), TrackOfDay.pick(day)
		t.expect(a == b, "deterministic for one day")
		local seen = {}
		for yday = 1, #RaceTracks * 2 do
			seen[TrackOfDay.pick({ year = 2026, yday = yday }).id] = true
		end
		local count = 0
		for _ in seen do
			count += 1
		end
		t.expect(count == #RaceTracks, "the days rotate over the whole roster")
		-- A year boundary still moves the pick forward (yday resets, year ticks).
		t.expect(
			TrackOfDay.dayNumber({ year = 2027, yday = 1 })
				> TrackOfDay.dayNumber({ year = 2026, yday = 366 }),
			"the day-number keeps counting across years"
		)
	end)
end
