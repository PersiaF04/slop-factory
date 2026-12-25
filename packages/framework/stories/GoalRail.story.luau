local GoalRail = require("../src/GoalRail")
local StoryKit = require("./StoryKit")

local function rows(goals: { GoalRail.Goal }, calm: boolean?): { string }
	local texts = {}
	for _, slot in GoalRail.step(GoalRail.new(), goals, 0) do
		local effect = if calm then "fill" else slot.effect
		table.insert(
			texts,
			`{slot.horizon} · {slot.text} — {math.floor(slot.fill * 100)}% [{effect}]`
		)
	end
	return texts
end

return {
	story = function()
		local root, section = StoryKit.sheet("GoalRail")
		StoryKit.lines(section("empty"), rows({}))
		local goal = { id = "g", text = "Hatch 3 eggs", progress = 0.85 }
		StoryKit.lines(section("nearly done"), rows({ goal }))
		goal.progress = 1
		StoryKit.lines(section("complete"), rows({ goal }))
		StoryKit.lines(section("reduced motion"), rows({ goal }, true))
		return root
	end,
}
