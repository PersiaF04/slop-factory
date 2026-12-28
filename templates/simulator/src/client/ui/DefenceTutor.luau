--!strict
-- The Critter Defence tutorial overlay (#1611): a thin adapter over ui/TutorOverlay —
-- DefenceSync step ids (place|watch|buy|go|done) map to lines in Defence.TEXT.tutorial
-- and aims (the build pad through the world resolver, the rest HUD elements). `done`
-- has no line, so the overlay hides; an unknown step hides it too.
local TutorOverlay = require("./TutorOverlay")

local DefenceTutor = {}

-- Step -> the control the arrow names: "pad" resolves through the world path, the rest
-- are GuiObjects (or resolvers for one) in `d.aim`.
local AIM = { place = "pad", watch = "wave", buy = "tray", go = "go" }

function DefenceTutor.mount(d: any)
	local overlay = TutorOverlay.mount({
		rbx = d.rbx,
		name = "DefenceTutor",
		Theme = d.Theme,
		tokens = d.tokens,
		motion = d.motion,
		phone = d.phone,
		Fit = d.Fit,
		slot = d.slot,
		layer = d.layer,
		place = d.place,
		project = d.project,
		onFrame = d.onFrame,
		idle = d.idle,
		aim = function(name: string)
			if name == "pad" then -- a world position resolver, not an element
				return nil
			end
			local a = d.aim[name] -- a GuiObject, or a resolver for one (the tray streams in)
			return if type(a) == "function" then a() else a
		end,
		world = function(name: string)
			return if name == "pad" and d.aim.pad then d.aim.pad() else nil
		end,
	})
	return {
		render = function(step: any)
			local text = step and d.text[step]
			overlay.render(if text then { text = text, aim = AIM[step] } else nil)
		end,
	}
end

return DefenceTutor
