local RewardFx = require("../src/RewardFx")
local StoryKit = require("./StoryKit")

local rarities = {
	{ name = "common", weight = 70 },
	{ name = "epic", weight = 25 },
	{ name = "legendary", weight = 5 },
}

return {
	story = function()
		local root, section = StoryKit.sheet("RewardFx")
		StoryKit.lines(section("empty"), { `{#RewardFx.take({}, 3)} reveals queued` })
		StoryKit.lines(section("nearly done"), {
			`counter at 85%: {math.floor(RewardFx.counterValue(0, 250, 0.85))} coins`,
			`epic pull is toast-worthy: {RewardFx.isToastWorthy(rarities, "epic")}`,
		})
		StoryKit.lines(section("complete"), {
			`pop: {RewardFx.popText(250, "coins")}`,
			`legendary is toast-worthy: {RewardFx.isToastWorthy(rarities, "legendary")}`,
		})
		StoryKit.lines(section("reduced motion"), {
			`legendary reveal: {RewardFx.revealSeconds(rarities, "legendary")}s — reduced: instant`,
		})
		return root
	end,
}
