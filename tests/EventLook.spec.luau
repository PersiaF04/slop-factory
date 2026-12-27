-- EventLook (#1145): a weekend event's look — the derived tokens only while it runs, a
-- countdown that never rounds a deadline closer, the week-before tease, and no invented clock.
local EventLook = require("../templates/simulator/src/shared/EventLook")
local Rules = require("../templates/simulator/src/shared/Rules")
local Theme = require("../templates/simulator/src/shared/Theme")

local DAY = 86400
local START = 100 * DAY
local CONFIG = {
	publish = { universeId = 1, devPlaceId = 7, livePlaceId = 8 },
	event = { id = "e", name = "E", starts = START, ends = START + 3 * DAY, devAlways = true },
}

return function(t)
	t.test("the clock floors: days and hours, hours and minutes, then seconds", function()
		t.expect(
			EventLook.clock(2 * DAY + 4 * 3600 + 3599) == "2d 04h",
			EventLook.clock(2 * DAY + 4 * 3600 + 3599)
		)
		t.expect(EventLook.clock(5 * 3600 + 7 * 60 + 59) == "5h 07m")
		t.expect(EventLook.clock(12 * 60 + 9.9) == "12m 09s")
		t.expect(EventLook.clock(-5) == "0m 00s", "never negative")
	end)

	t.test("running: the event's tokens and the real seconds to its end", function()
		local look = EventLook.state(CONFIG, START + DAY + 0.5, 8, Rules)
		t.expect(look.phase == "on" and look.left == 2 * DAY - 1, `{look.phase} {look.left}`)
		t.expect(look.tokens.accent == EventLook.HUE and look.tokens.kraft ~= Theme.base.kraft)
		local title, clock = EventLook.ribbon(look, "Iron Tempest")
		t.expect(title == "Iron Tempest is on!" and clock == "Ends in 1d 23h", tostring(clock))
	end)

	t.test("the week before teases the start; earlier and after, nothing", function()
		local soon = EventLook.state(CONFIG, START - 3600, 8, Rules)
		t.expect(soon.phase == "soon" and soon.left == 3600 and soon.tokens == Theme.base)
		local title, clock = EventLook.ribbon(soon, "Iron Tempest")
		t.expect(title == "Iron Tempest is coming" and clock == "Starts in 1h 00m", tostring(clock))
		t.expect(EventLook.state(CONFIG, START - 8 * DAY, 8, Rules).phase == "off", "too early")
		local over = EventLook.state(CONFIG, START + 4 * DAY, 8, Rules)
		t.expect(over.phase == "off" and over.left == 0 and over.tokens == Theme.base, "over")
		t.expect(EventLook.state({}, START, 8, Rules).phase == "off", "no event in the spec")
	end)

	t.test("a dev place past the window runs it with no invented clock", function()
		local look = EventLook.state(CONFIG, START + 9 * DAY, 7, Rules)
		local title, clock = EventLook.ribbon(look, "Iron Tempest")
		t.expect(look.phase == "on" and look.left == 0 and clock == nil, title)
	end)

	t.test("a spec colour overrides the hue; the ribbon's text reads on it", function()
		local own = EventLook.tokens({ event = { colour = "#7a4fd0" } })
		t.expect(own.accent == "#7a4fd0", own.accent)
		for _, tokens in { own, EventLook.tokens(CONFIG) } do
			local ink = Theme.textOn(tokens, "accent")
			t.expect(Theme.contrast(ink, tokens.accent) >= 4.5, `{tokens.accent} AA`)
		end
	end)
end
