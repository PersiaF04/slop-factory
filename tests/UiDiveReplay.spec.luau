-- DiveReplay (#1842 V3): the landing strip shows the contract's grade, a score count-up
-- and the stars; Watch only on a miss or a too-fast landing replays the buffer as a trail.
local FakeUi = require("./FakeUi")
local DiveMap = require("../templates/simulator/src/client/ui/DiveMap")
local DiveReplay = require("../templates/simulator/src/client/ui/DiveReplay")
local DiveCourse = require("../templates/simulator/src/shared/DiveCourse")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(pts: { any }?)
	local rbx, made = FakeUi.world()
	local delays = {}
	local replay = DiveReplay.new({
		rbx = rbx,
		theme = Theme,
		S = DiveCourse,
		fit = function() end,
		slots = { diveReplay = {} },
		layer = function()
			return {}
		end,
		phone = true,
		delay = function(_t, f)
			table.insert(delays, f)
		end,
		map = DiveMap.build,
		pad = { x = 120, z = 310, r = 12 },
		samples = function()
			return pts or {}
		end,
	})
	local function get(name: string)
		for _, n in made do
			if n.Name == name then
				return n
			end
		end
	end
	return { replay = replay, delays = delays, get = get }
end

return function(t)
	t.test("the landing shows grade, count-up and stars; Watch on miss or fast", function()
		local r = rig()
		r.replay.result({ dist = 2, radius = 12, score = 1240, best = 2100 })
		t.expect(r.get("Grade").Text == "Bullseye!", "grade")
		t.expect(r.get("Stars").Text == "★★☆", "two stars")
		for _, f in r.delays do
			f()
		end
		t.expect(r.get("Score").Text == "1240", "count-up settles")
		t.expect(r.get("Watch").Visible == false, "no Watch on a bullseye")
		r.replay.result({ dist = 40, radius = 12, score = 100, best = 2100 })
		local miss = r.get("Grade").Text == "Missed the island"
		t.expect(miss and r.get("Watch").Visible, "miss → Watch")
		-- 8 studs: on the pad, past the 5-stud bullseye of the upscaled 21-stud pad (#1756)
		r.replay.result({ dist = 8, radius = 21, score = 900, best = 2100, fast = true })
		t.expect(r.get("Grade").Text == "On the pad" and r.get("Watch").Visible, "fast → Watch")
	end)

	t.test("Watch replays the buffer as a dotted trail over the mini map", function()
		local pts = {}
		for i = 1, 6 do
			pts[i] = { x = 120 + i * 4, z = 310 - i * 3 }
		end
		local r = rig(pts)
		r.replay.result({ dist = 40, radius = 12, score = 100, best = 2100 })
		r.replay.watch()
		t.expect(r.get("Map").Visible and r.get("Island").Visible ~= false, "the map")
		local shown = 0
		for i = 1, DiveMap.DOTS do
			local dot = r.get(`Dot{i}`)
			if dot.Visible then
				shown += 1
				local x, y = dot.Position.X.Scale, dot.Position.Y.Scale
				t.expect(x >= 0 and x <= 1 and y >= 0 and y <= 1, `dot {i} inside the map`)
			end
		end
		t.expect(shown == 6, "a dot a sample")
		r.replay.hide()
		t.expect(r.get("DiveReplay").Visible == false and r.get("Map").Visible == false, "hidden")
	end)
end
