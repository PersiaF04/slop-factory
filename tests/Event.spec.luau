-- Limited-time event contract (#981): the window, the Dev override and the hourly raid clock.
local Rules = require("../templates/simulator/src/shared/Rules")

local CONFIG = {
	publish = { universeId = 1, devPlaceId = 7, livePlaceId = 8 },
	event = {
		id = "e",
		name = "E",
		starts = 1000,
		ends = 2000,
		currency = "Static",
		devAlways = true,
		earn = { perTap = 1, pinataHit = 25, pinataBreak = 500 },
		raid = { every = 3600, length = 180, warn = 300, shields = 3, perPlayer = 2 },
	},
}

return function(t)
	t.test("the event runs only inside its window, except always in Dev", function()
		local on, left = Rules.event(CONFIG, 500, 8)
		t.expect(not on and left == 500, "before: waits 500 s")
		on, left = Rules.event(CONFIG, 1500, 8)
		t.expect(on and left == 500, "inside: 500 s left")
		t.expect(not (Rules.event(CONFIG, 2000, 8)), "over at ends")
		t.expect((Rules.event(CONFIG, 99999, 7)), "Dev place: always on")
		t.expect(not (Rules.event({}, 1500, 8)), "no event block: off")
	end)
	t.test("the raid warns, runs for its length, then rests until the next hour", function()
		local phase, left = Rules.raid(CONFIG, 3600 * 5 + 10)
		t.expect(phase == "on" and left == 170, `{phase} {left}`)
		phase, left = Rules.raid(CONFIG, 3600 * 5 + 3400)
		t.expect(phase == "warn" and left == 200, `{phase} {left}`)
		phase, left = Rules.raid(CONFIG, 3600 * 5 + 1000)
		t.expect(phase == "off" and left == 2300, `{phase} {left}`)
		t.expect(Rules.raidShields(CONFIG, 4) == 11, "3 + 2 per player")
	end)
	t.test("Static is flat per beat and only while the event runs", function()
		t.expect(Rules.eventStatic(CONFIG, "perTap", 1500, 8) == 1, "1 per tap")
		t.expect(Rules.eventStatic(CONFIG, "pinataHit", 1500, 8) == 25, "25 per piñata hit")
		t.expect(Rules.eventStatic(CONFIG, "pinataBreak", 1500, 8) == 500, "500 per break")
		t.expect(Rules.eventStatic(CONFIG, "perTap", 2500, 8) == 0, "nothing after the event")
		t.expect(Rules.eventStatic(CONFIG, "perTap", 2500, 7) == 1, "always in Dev")
		t.expect(Rules.eventStatic(CONFIG, "other", 1500, 8) == 0, "an unknown beat earns 0")
		t.expect(Rules.eventStatic({}, "perTap", 1500, 8) == 0, "no event block: 0")
	end)
end
