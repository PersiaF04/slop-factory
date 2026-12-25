local SessionHooks = require("../src/SessionHooks")
local StoryKit = require("./StoryKit")

local config = { currency = "coins", rewards = { 10, 20, 30 } }

local function cells(data: any): { string }
	local texts = {}
	for _, cell in SessionHooks.calendar(config, data, 0) do
		table.insert(texts, `Day {cell.streak} ({cell.state}): +{cell.reward} coins`)
	end
	return texts
end

return {
	story = function()
		local root, section = StoryKit.sheet("SessionHooks")
		StoryKit.lines(section("empty"), cells({}))
		StoryKit.lines(section("nearly done"), cells({ daily = { day = -1, streak = 6 } }))
		local lines = SessionHooks.summary(
			{ coins = 240 },
			{ name = "Prestige", needed = 300, progress = 240 }
		)
		local away = SessionHooks.away("coins", 1, 7200)
		if away then
			table.insert(lines, `while away: +{away.amount} {away.currency}`)
		end
		StoryKit.lines(section("complete"), lines)
		StoryKit.lines(
			section("reduced motion"),
			{ `event ends in {SessionHooks.countdown(4800, 0)}` }
		)
		return root
	end,
}
