-- UiRaceMinimap (#1756): the top-band progress strip — eight dots ordered by
-- progress, the local player in premium gold, inside the landscape safe area.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox") :: any
local Minimap = require("../templates/simulator/src/client/ui/RaceMinimap")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(prog)
	local d = {
		rbx = roblox,
		theme = Theme,
		phone = true,
		layer = roblox.Instance.new("Frame"),
		slots = Slots,
		S = RaceTrack,
		fit = function() end,
		prog = prog,
	}
	return Minimap.new(d)
end

-- The field the MinigameSync payload carries: the human a quarter round in (0.25),
-- counted in the track's own checkpoints so a longer course keeps the same field.
local function field()
	local f = { { name = "You", self = true, lap = 1, next = RaceTrack.CHECKPOINTS // 4 + 1 } }
	for i, u in { 0.9, 0.5, 0.35, 0.2, 0.1, 0.05, 0.01 } do
		f[#f + 1] = { name = `Bot{i}`, bot = true, u = u }
	end
	return f
end

return function(t)
	t.test("eight dots in progress order, the local player in premium gold", function()
		local strip = rig()
		strip.render({ phase = "racing", racers = field() })
		t.expect(strip.root.Visible, "the strip shows while racing")
		local lead, you, last = strip.root.Dot1, strip.root.Dot4, strip.root.Dot8
		t.expect(lead.Position.X.Scale > last.Position.X.Scale, "the leader leads")
		local premium, sky =
			roblox.Color3.fromHex(Theme.base.premium), roblox.Color3.fromHex(Theme.base.sky)
		t.expect(you.BackgroundColor3 == premium, "the local player is gold")
		t.expect(lead.BackgroundColor3 == sky, "the field rides sky")
		strip.render({ phase = "lobby", racers = field() })
		t.expect(not strip.root.Visible, "hidden outside the run")
	end)

	t.test("a player's dot reads the stamped RaceLap/RaceNext attributes", function()
		local strip = rig(function(name)
			if name == "You" then
				return 1, RaceTrack.CHECKPOINTS -- deps.prog stamped the last gate: past the 0.9 bot
			end
			return nil
		end)
		strip.render({ phase = "racing", racers = field() })
		-- The stamped (n-1)/n (23/24 = 0.958) outranks the spline's 0.9: the stamps win.
		local gold = roblox.Color3.fromHex(Theme.base.premium)
		t.expect(strip.root.Dot1.BackgroundColor3 == gold, "the stamps lead")
		t.expect(Minimap.u({ place = 2 }, 12, 1) == 1, "a finisher pins at the line")
	end)

	t.test("the slot sits in the top band and RaceMount mounts it last", function()
		local slot = Slots.raceMinimap
		t.expect(slot.overlay and slot.group == "front" and slot.race, "a front race overlay")
		local s = Fit.SCREENS.landscape
		local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
		local r = Fit.rect(slot, area)
		t.expect(r.y >= area.y and r.y + r.height <= area.y + area.height * 0.12, "top band")
		t.expect(r.x >= area.x and r.x + r.width <= area.x + area.width, "in the safe area")
		t.expect(r.width >= area.width * 0.9 and r.height >= 15, "wide but slim, legible")
		local init = fs.readFile("templates/simulator/src/client/RaceMount.luau")
		local at = init:find("require(script.Parent.ui.RaceMinimap).mount(env)", 1, true)
		local lobbyAt = init:find("RaceLobbyCard).mount", 1, true)
		t.expect(at ~= nil and lobbyAt ~= nil and at > lobbyAt, "mounted last in RaceMount.mount")
	end)
end
