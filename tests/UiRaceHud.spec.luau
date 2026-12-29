-- UiRaceHud (#1853 R3, relayout #1862): the top-strip row — place badge, Lap chip and
-- pips — the lobby chip, the KitTransient 3-2-1 that pops off at GO, the overtake
-- toast under the row, and render(nil) hiding.
local FakeUi = require("./FakeUi")
local RacePips = require("../templates/simulator/src/client/ui/RacePips")
local RaceHud = require("../templates/simulator/src/client/ui/RaceHud")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(scale: (() -> number)?)
	local rbx, made = FakeUi.world()
	local delays = {}
	local layers = {}
	local hud = RaceHud.new({
		rbx = rbx,
		theme = Theme,
		S = RaceTrack,
		fit = function() end,
		slots = { raceCount = {} },
		pips = RacePips.build,
		layer = function(name)
			layers[name] = layers[name] or {}
			return layers[name]
		end,
		phone = true,
		scale = scale,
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
	return { hud = hud, delays = delays, get = get, layers = layers }
end

return function(t)
	t.test("the strip row: badge, Lap and pips; the lobby chip hangs below (#1902 R8)", function()
		local r = rig()
		t.expect(r.get("RaceRow").Parent == r.layers.Topbar, "the row rides the top bar")
		local lobby = r.get("RaceLobby")
		t.expect(
			lobby.Parent == r.layers.Topbar and lobby.Position.Y.Offset > 40,
			"the lobby chip hangs under the strip, clear of the menu icons"
		)
		r.hud.render({ phase = "lobby", left = 12, ready = 3 })
		t.expect(lobby.Text == "Race in 0:12 · 3 ready", "the lobby line")
		t.expect(lobby.Visible and r.get("RaceRow").Visible == false, "chip, not row")
		t.expect(r.get("Go").Visible == false, "no GO yet")
		-- Lap 1 of LAPS: the cross-map course is one lap (#1756).
		r.hud.render({ phase = "racing", lap = 1, next = 5, place = 2, of = 4 })
		t.expect(lobby.Visible == false, "the chip folds for the run")
		t.expect(r.get("Place").Text == "2nd", "the place badge")
		t.expect(r.get("Place").BackgroundTransparency == 0, "the badge is a plate")
		t.expect(r.get("Lap").Text == `Lap 1/{RaceTrack.LAPS}`, "the lap chip")
		t.expect(
			r.get("Pip4").BackgroundTransparency == 0 and r.get("Pip6").BackgroundTransparency > 0,
			"pips"
		)
		r.hud.render({ phase = "racing", lap = RaceTrack.LAPS + 1, next = 1, place = 3, of = 4 })
		t.expect(
			r.get("Lap").Text == `Lap {RaceTrack.LAPS}/{RaceTrack.LAPS}`,
			"the lap clamps at LAPS"
		)
		r.hud.render(nil)
		t.expect(r.get("RaceRow").Visible == false, "render(nil) hides the row")
	end)

	t.test("the 3-2-1 is KitTransient and pops off at GO", function()
		local r = rig()
		t.expect(r.get("Go"):GetAttribute("KitTransient") == true, "KitTransient for the sweep")
		r.hud.render({ phase = "count", left = 2.4 })
		t.expect(r.get("Go").Visible and r.get("Go").Text == "3", "the count")
		t.expect(r.get("Go").TextScaled == true, "big and centred, not a strip digit")
		t.expect(r.get("RaceRow").Visible == false, "the row rests during the count")
		r.hud.render({ phase = "count", left = 0 })
		t.expect(r.get("Go").Text == "GO!", "GO at the line")
		for _, f in r.delays do
			f()
		end
		t.expect(r.get("Go").Visible == false, "GO pops off")
	end)

	t.test("a stranded digit flips to GO and pops when racing lands (#1902)", function()
		local r = rig()
		r.hud.render({ phase = "count", left = 0.4 }) -- the push stops at "1"
		t.expect(r.get("Go").Text == "1", "the count's last tick")
		r.hud.render({ phase = "racing", lap = 1, next = 1, place = 1, of = 4 })
		t.expect(r.get("Go").Text == "GO!", "racing flips the digit to GO")
		for _, f in r.delays do
			f()
		end
		t.expect(r.get("Go").Visible == false, "and it pops off")
	end)

	t.test("an overtake toasts under the row and fades", function()
		local r = rig()
		r.hud.render({ phase = "racing", lap = 2, next = 5, place = 2, of = 4 })
		r.hud.render({ phase = "racing", lap = 2, next = 5, place = 1, of = 4 }) -- an overtake
		t.expect(r.get("RaceToast").Text == "▲ Overtake!", "overtake up")
		r.hud.render({ phase = "racing", lap = 2, next = 6, place = 3, of = 4 }) -- overtaken
		t.expect(r.get("RaceToast").Text == "▼ Overtaken!", "overtaken down")
		for _, f in r.delays do
			f()
		end
		t.expect(r.get("RaceToast").Visible == false, "the toast fades")
	end)

	t.test("the row takes the device scale — 1.7 on tablet, never under 1 (#1902 R7)", function()
		local r = rig(function()
			return 1.7
		end)
		r.hud.render({ phase = "lobby", left = 12, ready = 3 })
		local row, toast = r.get("RaceRow"), r.get("RaceToast")
		t.expect(
			row:FindFirstChild("Scale").Scale == 1.7 and toast:FindFirstChild("Scale").Scale == 1.7,
			"row and toast ride the tablet scale"
		)
		local phone = rig(function()
			return 0.6 -- a viewport under the reference short side
		end)
		phone.hud.render({ phase = "lobby", left = 5, ready = 1 })
		t.expect(phone.get("RaceRow"):FindFirstChild("Scale").Scale == 1, "phones never shrink")
	end)
end
