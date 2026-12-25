-- StreakPanel (#334): the texts a StreakSync view turns into.
local StreakPanel = require("../packages/framework/src/StreakPanel")

local function view(ready: boolean, day: number, events: { any }?): any
	return {
		ready = ready,
		day = day,
		reward = if ready then 10 * day else 0,
		rewards = { 10, 20, 30 },
		events = events or {},
		now = 1000,
	}
end

return function(t)
	t.test("lines mark today's day, the claim and the event's time left", function()
		local lines = StreakPanel.lines(
			view(true, 2, { { id = "frost", endsAt = 1000 + 3600 + 300 } }),
			StreakPanel.STRINGS
		)
		t.expect(lines.days[2] == "> Day 2: 20" and lines.days[1] == "Day 1: 10")
		t.expect(lines.claim == "Claim 20" and lines.event == "frost ends in 1h 5m", lines.event)
		local done = StreakPanel.lines(view(false, 4), StreakPanel.STRINGS)
		t.expect(
			done.claim == "Come back tomorrow"
				and done.days[1] == "> Day 1: 10"
				and done.event == ""
		)
		t.expect(StreakPanel.duration(30) == "30s" and StreakPanel.duration(-5) == "0s")
	end)
end
