local LiveEvents = require("../packages/framework/src/LiveEvents")
local Multipliers = require("../packages/framework/src/Multipliers")

local DAY = 86400
local T0 = 1798761600 -- 2027-01-01 00:00 UTC, a Friday
local schedule = {
	{ id = "frost", startsAt = T0, endsAt = T0 + 3 * DAY, boost = 1, items = { "FrostHat" } },
	{ id = "bonus", startsAt = T0 + DAY, endsAt = T0 + 2 * DAY, boost = 0.5 },
}

return function(t)
	t.test("events run from startsAt up to but not including endsAt", function()
		t.expect(#LiveEvents.active(schedule, T0 - 1) == 0)
		t.expect(#LiveEvents.active(schedule, T0) == 1)
		t.expect(#LiveEvents.active(schedule, T0 + DAY) == 2)
		t.expect(#LiveEvents.active(schedule, T0 + 3 * DAY) == 0)
	end)

	t.test("overlapping boosts add up in the event multiplier source", function()
		local stack = { event = LiveEvents.boosts(schedule, T0 + DAY), pass = { 1 } }
		t.expect(Multipliers.total(stack) == 2 * 2.5)
		t.expect(Multipliers.total({ event = LiveEvents.boosts(schedule, T0 + 4 * DAY) }) == 1)
	end)

	t.test("limited items sell only while their event runs", function()
		t.expect(not LiveEvents.onSale(schedule, "FrostHat", T0 - 1))
		t.expect(LiveEvents.onSale(schedule, "FrostHat", T0 + DAY))
		t.expect(not LiveEvents.onSale(schedule, "FrostHat", T0 + 3 * DAY))
		t.expect(
			LiveEvents.onSale(schedule, "PlainHat", T0 - 1),
			"unlisted items are always on sale"
		)
	end)

	t.test("validate names each bad event", function()
		t.expect(#LiveEvents.validate(schedule) == 0)
		local errors = LiveEvents.validate({
			{ id = "a", startsAt = T0, endsAt = T0 },
			{ id = "a", startsAt = T0, endsAt = T0 + 1, boost = -1 },
		})
		t.expect(#errors == 3, table.concat(errors, "; "))
		t.expect(string.find(errors[1], "events[1] (a)", 1, true))
		t.expect(
			#LiveEvents.validate({ { startsAt = 1, endsAt = 2 } :: any }) == 1,
			"a missing id is an error"
		)
	end)

	t.test("weekend preset covers Saturday and Sunday UTC", function()
		local weekends = LiveEvents.weekends(T0, 2, 1)
		t.expect(#weekends == 2 and #LiveEvents.validate(weekends) == 0)
		t.expect(weekends[1].startsAt == T0 + DAY and weekends[1].endsAt == T0 + 3 * DAY)
		t.expect(weekends[2].startsAt == T0 + 8 * DAY)
		t.expect(
			LiveEvents.weekends(T0 + DAY, 1, 1)[1].startsAt == T0 + DAY,
			"starting on Saturday keeps it"
		)
	end)
end
