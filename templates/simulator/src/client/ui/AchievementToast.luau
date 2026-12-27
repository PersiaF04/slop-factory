--!strict
-- AchievementToast (#1201, part of #1175): the queue behind the achievement card. The SERVER
-- stamps each badge or milestone and AchievementSync carries the new ids; each one shows on
-- the card with a small chime for Achievements.HOLD seconds, then the next slides in. It waits
-- while a bigger celebration (the level-up card) holds the screen. Non-interactive: taps pass
-- through, so it binds no input and sends nothing to the server.
--
--   local toast = AchievementToast.new(env, card, { rules = Achievements, list = defs })
--   toast.push(newIds) -- from AchievementSync
local AchievementToast = {}

AchievementToast.WAIT = 0.5 -- seconds between looks while another celebration holds the screen

export type Env = {
	delay: (number, () -> ()) -> (), -- task.delay
	chime: () -> (), -- the existing sfx cue, muted by the Sound effects setting
	blocked: (() -> boolean)?, -- true while a bigger celebration shows
}

function AchievementToast.new(env: Env, card: any, o: { rules: any, list: { any } })
	local rules, byId, queue, busy = o.rules, {}, o.rules.queue(), false
	for _, def in o.list do
		byId[def.id] = def
	end
	local function nextToast()
		if env.blocked and env.blocked() then
			return env.delay(AchievementToast.WAIT, nextToast)
		end
		local id = rules.pop(queue)
		if not id then
			busy = false
			return
		end
		local def = byId[id]
		if not def then -- not in this build's list: the log still has it
			return nextToast()
		end
		card.show(def)
		env.chime()
		env.delay(rules.HOLD, function()
			card.hide(nextToast)
		end)
	end
	local toast = {}
	function toast.push(ids: { string })
		rules.push(queue, ids)
		if not busy and #queue > 0 then
			busy = true
			nextToast()
		end
	end
	return table.freeze(toast)
end

return table.freeze(AchievementToast)
