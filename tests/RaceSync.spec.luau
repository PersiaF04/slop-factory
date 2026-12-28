-- RaceSync (#1862 R2): the payload carries track/of, extra fields win, and a racer's
-- live lap/next/place/meter/drafted fill the rest.
local RaceSync = require("../templates/simulator/src/shared/RaceSync")

return function(t)
	t.test("fields fill from the racer and extra wins", function()
		local loop = {
			place = function()
				return 2
			end,
		}
		local r = { id = "a", run = { lap = 2, next = 7 }, meter = 0.4, draft = 1.2 }
		local f = RaceSync.fields(loop, "meadow", 4, r, { countdown = 3 })
		t.expect(f.track == "meadow" and f.of == 4, "track and field size")
		t.expect(f.lap == 2 and f.next == 7 and f.place == 2, "the run")
		t.expect(f.meter == 0.4 and f.drafted == 1.2, "meter and draft")
		t.expect(f.countdown == 3, "extra rides")
		local w = RaceSync.fields(loop, "meadow", 4, r, { lap = 3, place = 1 })
		t.expect(w.lap == 3 and w.place == 1, "extra wins")
		t.expect(RaceSync.fields(loop, "meadow", 4, nil, nil).lap == nil, "no racer, no run")
	end)
end
