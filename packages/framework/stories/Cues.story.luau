local Cues = require("../src/Cues")
local StoryKit = require("./StoryKit")

local function marks(parent: GuiObject, state: Cues.State, cues: { Cues.Cue })
	local live = Cues.visible(state, cues)
	if #live == 0 then
		StoryKit.lines(parent, { "no cues" })
	end
	for _, cue in live do
		Cues.mark(parent, cue)
	end
end

return {
	summary = "Menu dots, best-buy pulse and the idle nudge; acted-on cues never return.",
	story = function()
		local root, section = StoryKit.sheet("Cues")
		local cues = { Cues.dot("new-pet", "Index"), Cues.upgrade("Forge") }
		marks(section("empty"), Cues.new(), {})
		marks(section("nearly done"), Cues.new(), cues)
		local done = Cues.new()
		Cues.act(done, "new-pet")
		Cues.act(done, "upgrade:Forge")
		marks(section("complete"), done, cues)
		local idle = Cues.new()
		Cues.step(idle, Cues.NUDGE_AFTER + 1, false)
		local nudge = Cues.nudge(idle, "Rebirth")
		marks(section("reduced motion"), idle, if nudge then { nudge } else {})
		return root
	end,
}
