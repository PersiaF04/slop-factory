-- ComboRing (#1203): the combo meter's timer ring under the Lune roblox fake: built empty, a
-- drain is two linear tweens (the right half waits out the left), and stop cancels them.
local roblox = require("@lune/roblox")
local Ring = require("../templates/simulator/src/client/ui/ComboRing")
local ComboMeter = require("../templates/simulator/src/shared/ComboMeter")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local made = {}
	local tweens = {
		Create = function(_, inst: any, info: any, goal: any)
			local tween =
				{ inst = inst, info = info, goal = goal, played = false, cancelled = false }
			function tween.Play()
				tween.played = true
			end
			function tween.Cancel()
				tween.cancelled = true
			end
			table.insert(made, tween)
			return tween
		end,
	}
	local info = { -- the fake TweenInfo keeps its time and delay
		new = function(time: number, _, _, _, _, wait: number)
			return { time = time, wait = wait }
		end,
	}
	local env = { rbx = setmetatable({ TweenInfo = info }, { __index = roblox }), tweens = tweens }
	local disc = roblox.Instance.new("Frame")
	return Ring.new(env, { parent = disc, theme = Theme, rules = ComboMeter }), made, disc
end

return function(t)
	t.test("built empty on the disc: a track and two clipped halves", function()
		local ring, _, disc = rig()
		t.expect(ring.frame.Parent == disc and ring.frame.Name == "TimerRing", "on the disc")
		t.expect(ring.halves[1].Rotation == 0 and ring.halves[2].Rotation == 180, "empty")
		t.expect(ring.halves[1].Parent.Parent.Parent.ClipsDescendants, "each half is clipped")
	end)

	t.test("a drain starts full and runs two linear halves back to empty", function()
		local ring, made = rig()
		ring.drain(1.4)
		t.expect(ring.halves[1].Rotation == 180 and ring.halves[2].Rotation == 360, "full")
		t.expect(#made == 2 and made[1].played and made[2].played, "two tweens")
		t.expect(made[1].inst == ring.halves[2] and made[1].goal.Rotation == 180, "left first")
		t.expect(made[2].inst == ring.halves[1] and made[2].goal.Rotation == 0, "then right")
		t.expect(made[1].info.time == 0.7 and made[1].info.wait == 0, "half the time each")
		t.expect(made[2].info.wait == 0.7, "the right half waits out the left")
	end)

	t.test("a part-spent drain starts at what is left and keeps the full ring's pace", function()
		local ring, made = rig()
		ring.drain(20, 0.25)
		t.expect(ring.halves[1].Rotation == 90 and ring.halves[2].Rotation == 180, "a quarter")
		t.expect(made[1].info.time == 0 and made[2].info.time == 5, "the right half's 5 s only")
		t.expect(made[2].info.wait == 0, "nothing to wait out")
		ring.drain(2, 0.75)
		t.expect(made[3].info.time == 0.5 and made[4].info.wait == 0.5, "the left half's rest")
		t.expect(made[4].info.time == 1, "then the whole right half")
	end)

	t.test("a new drain or a stop cancels the running tweens", function()
		local ring, made = rig()
		ring.drain(1)
		ring.drain(1)
		t.expect(made[1].cancelled and made[2].cancelled and not made[3].cancelled, "restarted")
		ring.stop()
		t.expect(made[3].cancelled and made[4].cancelled, "stopped")
		ring.fill(0.5)
		t.expect(ring.halves[1].Rotation == 180 and ring.halves[2].Rotation == 180, "half")
	end)
end
