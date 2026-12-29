-- UiRaceHud (#1853 R3): the lobby line and 3-2-1-GO, lap and place with the
-- overtake arrow, the pip fill, and render(nil) hiding.
local FakeUi = require("./FakeUi")
local RacePips = require("../templates/simulator/src/client/ui/RacePips")
local RaceHud = require("../templates/simulator/src/client/ui/RaceHud")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local rbx, made = FakeUi.world()
	local delays = {}
	local hud = RaceHud.new({
		rbx = rbx,
		theme = Theme,
		S = RaceTrack,
		fit = function() end,
		slots = { raceHud = {}, raceCount = {} },
		pips = RacePips.build,
		layer = function()
			return {}
		end,
		phone = true,
		delay = function(_t, f)
			table.insert(delays, f)
		end,
	})
	local function get(name: string)
		for _, n in made do
			if n.Name == name then
				return n
			end
		end
	end
	return { hud = hud, delays = delays, get = get }
end

return function(t)
	t.test("the lobby line and the 3-2-1-GO countdown", function()
		local r = rig()
		r.hud.render({ phase = "lobby", left = 12, ready = 3 })
		t.expect(r.get("Lap").Text == "Race in 0:12 · 3 ready", "the lobby line")
		t.expect(r.get("Go").Visible == false, "no GO yet")
		r.hud.render({ phase = "count", left = 2.4 })
		t.expect(r.get("Go").Visible and r.get("Go").Text == "3", "the count")
		t.expect(r.get("Go").TextScaled == true, "big and centred, not a strip digit")
		t.expect(r.get("RaceHud").Visible == false, "the strip rests during the count")
		r.hud.render({ phase = "count", left = 0 })
		t.expect(r.get("Go").Text == "GO!", "GO at the line")
	end)

	t.test("lap, place, the overtake arrow and the pip fill", function()
		local r = rig()
		r.hud.render({ phase = "racing", lap = 2, next = 5, place = 2, of = 4 })
		t.expect(r.get("Lap").Text == "Lap 2/3", "the lap")
		t.expect(r.get("Place").Text == "2nd of 4", "the place")
		t.expect(r.get("Place").BackgroundTransparency == 0, "the place badge is framed")
		t.expect(
			r.get("Pip4").BackgroundTransparency == 0 and r.get("Pip5").BackgroundTransparency > 0,
			"pips"
		)
		r.hud.render({ phase = "racing", lap = 2, next = 5, place = 1, of = 4 }) -- an overtake
		t.expect(r.get("Arrow").Text == "▲", "overtake up")
		r.hud.render({ phase = "racing", lap = 2, next = 6, place = 3, of = 4 }) -- overtaken
		t.expect(r.get("Arrow").Text == "▼", "overtaken down")
		for _, f in r.delays do
			f()
		end
		t.expect(r.get("Arrow").Visible == false, "the arrow fades")
		r.hud.render({ phase = "racing", lap = 4, next = 1, place = 3, of = 4 })
		t.expect(r.get("Lap").Text == "Lap 3/3", "the lap clamps at LAPS")
		r.hud.render(nil)
		t.expect(r.get("RaceHud").Visible == false, "render(nil) hides")
	end)
end
