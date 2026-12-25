local StreakPanel = require("../src/StreakPanel")
local StoryKit = require("./StoryKit")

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

local function texts(v: any): { string }
	local lines = StreakPanel.lines(v, StreakPanel.STRINGS)
	local out = table.clone(lines.days)
	table.insert(out, `claim: {lines.claim}`)
	table.insert(out, `event: {lines.event}`)
	return out
end

return {
	summary = "The streak panel's texts per view: claimable day, running event, done week.",
	story = function()
		local root, section = StoryKit.sheet("StreakPanel")
		StoryKit.lines(section("empty"), texts(view(false, 1)))
		StoryKit.lines(section("nearly done"), texts(view(true, 6)))
		StoryKit.lines(
			section("complete"),
			texts(view(false, 7, { { id = "frost", endsAt = 4600 } }))
		)
		StoryKit.lines(section("reduced motion"), texts(view(false, 7)))
		return root
	end,
}
