-- The daily streak calendar (#1183): a week of tickets read from the server's StreakSync view.
local StreakCalendar = require("../templates/simulator/src/shared/StreakCalendar")

local WEEK = { 500, 500, 1000, 1000, 1500, 1500, 2500 }

local function states(view: any): string
	local out = {}
	for _, ticket in StreakCalendar.tickets(view) do
		table.insert(out, `{ticket.day}{string.sub(ticket.state, 1, 1)}`)
	end
	return table.concat(out, " ")
end

return function(t)
	t.test("a ready view stamps the days before today and pulses today's ticket", function()
		local view = { ready = true, day = 3, rewards = WEEK }
		t.expect(states(view) == "1c 2c 3t 4l 5l 6l 7l", states(view))
		local tickets = StreakCalendar.tickets(view)
		t.expect(tickets[3].reward == 1000 and tickets[7].big and not tickets[6].big)
	end)

	t.test("after a claim the next ticket waits for tomorrow", function()
		local view = { ready = false, day = 3, rewards = WEEK }
		t.expect(states(view) == "1c 2c 3c 4n 5l 6l 7l", states(view))
	end)

	t.test("a finished week keeps its stamps, then the next week numbers on", function()
		t.expect(states({ ready = false, day = 7, rewards = WEEK }) == "1c 2c 3c 4c 5c 6c 7c")
		local next = { ready = true, day = 8, rewards = WEEK }
		t.expect(states(next) == "8t 9l 10l 11l 12l 13l 14l", states(next))
		t.expect(StreakCalendar.tickets(next)[1].reward == 500)
	end)

	t.test("a new or unloaded save shows the week locked, and no streak shows nothing", function()
		t.expect(states({ ready = false, day = 0, rewards = WEEK }) == "1l 2l 3l 4l 5l 6l 7l")
		t.expect(states({ ready = true, day = 1, rewards = WEEK }) == "1t 2l 3l 4l 5l 6l 7l")
		t.expect(#StreakCalendar.tickets({ ready = false, day = 0, rewards = {} }) == 0)
	end)

	t.test("the flame is lit while a missed day cannot cost the streak", function()
		t.expect(StreakCalendar.protected({ freezes = nil }), "a pausing streak is always safe")
		t.expect(StreakCalendar.protected({ freezes = 1 }))
		t.expect(not StreakCalendar.protected({ freezes = 0 }))
	end)

	t.test("the countdown runs to the server's next day and never goes negative", function()
		local view = { ready = false, day = 2, nextAt = 1000, rewards = WEEK }
		t.expect(StreakCalendar.remaining(view, 900.5) == 100)
		t.expect(StreakCalendar.remaining(view, 2000) == 0)
		t.expect(StreakCalendar.remaining({ ready = true, nextAt = 1000 }, 0) == 0)
		t.expect(StreakCalendar.clock(7 * 3600 + 4 * 60 + 9) == "07:04:09")
		t.expect(StreakCalendar.clock(-5) == "00:00:00")
	end)

	t.test("a countdown that runs out shows the next ticket ready, for display only", function()
		local view = { ready = false, day = 7, reward = 0, nextAt = 1000, rewards = WEEK }
		t.expect(StreakCalendar.rolled(view, 999) == view, "unchanged before the day turns")
		local rolled = StreakCalendar.rolled(view, 1000)
		t.expect(rolled.ready and rolled.day == 8 and rolled.reward == 500 and not view.ready)
		t.expect(StreakCalendar.rolled(rolled, 5000) == rolled, "a ready view never rolls twice")
	end)

	t.test("every string is set, so the card never shows a blank", function()
		for key, text in StreakCalendar.STRINGS do
			t.expect(type(text) == "string" and #text > 0, key)
		end
	end)
end
