local SessionHooks = require("../packages/framework/src/SessionHooks")

local CONFIG = { currency = "Cash", rewards = { 10, 25, 50 } }

return function(t)
	t.test("the calendar marks today's claim and previews tomorrow", function()
		local cells = SessionHooks.calendar(CONFIG, {}, 0)
		t.expect(#cells == 7 and cells[1].state == "today" and cells[1].reward == 10)
		t.expect(cells[2].state == "next" and cells[2].reward == 25, "tomorrow is previewed")
		t.expect(cells[3].state == "locked")
		local claimed = SessionHooks.calendar(CONFIG, { daily = { day = 0, streak = 2 } }, 0)
		-- streak 2 already done, the day-3 reward opens tomorrow
		t.expect(claimed[1].streak == 3 and claimed[1].state == "next" and claimed[1].reward == 50)
		t.expect(claimed[2].state == "locked")
	end)

	t.test("away earnings cap at one night and skip short breaks", function()
		local away = SessionHooks.away("Cash", 0.5, 3600)
		t.expect(away ~= nil and away.amount == 1800 and away.currency == "Cash")
		local capped = assert(SessionHooks.away("Cash", 1, 24 * 3600))
		t.expect(capped.amount == SessionHooks.AWAY_CAP_SECONDS, "capped at 8h")
		t.expect(SessionHooks.away("Cash", 10, 30) == nil, "under a minute earns nothing")
		t.expect(SessionHooks.away("Cash", 0, 7200) == nil, "no rate, no line")
	end)

	t.test("the banner counts down in the biggest unit", function()
		t.expect(SessionHooks.countdown(3600 * 26, 0) == "1d 2h")
		t.expect(SessionHooks.countdown(3600 + 14 * 60, 0) == "1h 14m")
		t.expect(SessionHooks.countdown(570, 0) == "9m 30s")
		t.expect(SessionHooks.countdown(45, 0) == "45s")
		t.expect(SessionHooks.countdown(0, 10) == "0s", "past the end is zero, not negative")
	end)

	t.test("the summary lists gains then the milestone gap", function()
		local lines = SessionHooks.summary(
			{ Cash = 240, Gems = -5 },
			{ name = "Level 5", progress = 80, needed = 100 }
		)
		t.expect(#lines == 3)
		t.expect(lines[3] == "20 to Level 5")
		local reached = SessionHooks.summary(
			{ Cash = 10 },
			{ name = "Level 5", progress = 100, needed = 100 }
		)
		t.expect(reached[2] == "Level 5 reached")
		local empty = SessionHooks.summary({}, nil)
		t.expect(#empty == 1 and empty[1] == "No earnings this session")
	end)

	t.test("the summary gives the next milestone an ETA and shows the offline cap", function()
		local lines = SessionHooks.summary(
			{},
			{ name = "Zone 2", progress = 40, needed = 400, rate = 1 },
			SessionHooks.awayCap()
		)
		t.expect(lines[2] == "360 to Zone 2 (about 6m 0s)", lines[2])
		t.expect(lines[3] == "Offline progress keeps going for up to 8 h", lines[3])
		local slow = SessionHooks.summary(
			{},
			{ name = "Zone 2", progress = 0, needed = 10, rate = 0 }
		)
		t.expect(slow[2] == "10 to Zone 2" and #slow == 2, "no rate, no ETA and no cap line")
	end)

	t.test("an upgraded offline cap stays between 8 h and 24 h", function()
		t.expect(SessionHooks.awayCap(4 * 3600) == 12 * 3600)
		t.expect(SessionHooks.awayCap(100 * 3600) == 24 * 3600)
		t.expect(SessionHooks.awayCap(-5) == 8 * 3600)
		local away = SessionHooks.away("Cash", 1, 30 * 3600, SessionHooks.awayCap(100 * 3600))
		t.expect(away ~= nil and away.amount == 24 * 3600)
	end)
end
