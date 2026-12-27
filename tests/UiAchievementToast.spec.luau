-- AchievementToast (#1201): the toast queue on a fake card — shown in order with a chime each,
-- an id this build doesn't know skipped, and a wait while a bigger celebration shows.
local Toast = require("../templates/simulator/src/client/ui/AchievementToast")
local Achievements = require("../templates/simulator/src/shared/Achievements")
local Config = require("../games/kite-rush/Config")

local function rig()
	local s = { beats = {}, chimes = 0, blocked = false, shown = {} }
	local card = {
		show = function(def: any)
			table.insert(s.shown, def.id)
		end,
		hide = function(done: () -> ())
			done()
		end,
	}
	local toast = Toast.new({
		delay = function(_, fn: () -> ())
			table.insert(s.beats, fn)
		end,
		chime = function()
			s.chimes += 1
		end,
		blocked = function()
			return s.blocked
		end,
	}, card, { rules = Achievements, list = Achievements.list(Config) })
	function s.beat()
		table.remove(s.beats, 1)()
	end
	return toast, s
end

return function(t)
	t.test("shows the queue in order, a chime each, then rests", function()
		local toast, s = rig()
		toast.push({ "badge:firstHatch", "hatch:10" })
		t.expect(#s.shown == 1 and s.chimes == 1, "the first shows at once")
		toast.push({ "zone:cliffs" }) -- arrives mid-toast: queued, not shown over it
		t.expect(#s.shown == 1, "one at a time")
		s.beat()
		s.beat()
		t.expect(table.concat(s.shown, ",") == "badge:firstHatch,hatch:10,zone:cliffs", "in order")
		s.beat()
		t.expect(#s.beats == 0 and s.chimes == 3, "drained")
		toast.push({ "rebirth:1" })
		t.expect(s.shown[4] == "rebirth:1", "a later feat shows at once again")
	end)

	t.test("skips an unknown id and waits while a bigger celebration shows", function()
		local toast, s = rig()
		s.blocked = true
		toast.push({ "nope:x", "rebirth:5" })
		t.expect(#s.shown == 0 and #s.beats == 1, "held back")
		s.blocked = false
		s.beat()
		t.expect(s.shown[1] == "rebirth:5" and s.chimes == 1, "the unknown one is skipped")
	end)
end
