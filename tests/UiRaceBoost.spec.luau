-- UiRaceBoost (#1853 R3): the fill and cost notch, the dimmed button, the ring pop,
-- the slipstream chip and drafting streak, the tap's boost intent, render(nil) hides.
local FakeUi = require("./FakeUi")
local RaceMeter = require("../templates/simulator/src/client/ui/RaceMeter")
local RaceBoost = require("../templates/simulator/src/client/ui/RaceBoost")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local rbx, made = FakeUi.world()
	local delays, counts = {}, { boosts = 0 }
	local hud = RaceBoost.new({
		rbx = rbx,
		theme = Theme,
		S = RaceTrack,
		fit = function() end,
		slots = { raceBoost = {} },
		meter = RaceMeter.build,
		layer = function()
			return {}
		end,
		phone = true,
		motion = { scale = function() end, tween = function() end },
		delay = function(_t, f)
			table.insert(delays, f)
		end,
		boost = function()
			counts.boosts += 1
		end,
	})
	local function get(name: string)
		for _, n in made do
			if n.Name == name then
				return n
			end
		end
	end
	return { hud = hud, delays = delays, get = get, counts = counts }
end

return function(t)
	t.test("the fill, the notch and the dimmed button under cost", function()
		local r = rig()
		r.hud.render({ meter = RaceTrack.BOOST.cost - 0.01, drafted = 0 })
		local y = r.get("Fill").Size.Y.Scale
		t.expect(math.abs(y - (RaceTrack.BOOST.cost - 0.01)) < 1e-4, "the fill (f32)")
		t.expect(r.get("Boost").TextTransparency > 0, "dimmed under cost")
		local ny = r.get("Notch").Position.Y.Scale
		t.expect(math.abs(ny - (1 - RaceTrack.BOOST.cost)) < 1e-4, "the notch")
		r.hud.render({ meter = RaceTrack.BOOST.cost, drafted = 0 })
		t.expect(r.get("Boost").TextTransparency == 0, "lit at cost")
		r.get("Boost").Activated:Fire()
		t.expect(r.counts.boosts == 1, "the tap fires the boost intent")
		r.hud.render(nil)
		t.expect(r.get("RaceBoost").Visible == false, "render(nil) hides")
	end)

	t.test("the ring pop, the slipstream chip and the drafting streak", function()
		local r = rig()
		r.hud.render({ meter = 0.5, drafted = 0 })
		r.hud.ring()
		t.expect(r.get("Pop").Visible, "a ring pops +")
		for _, f in r.delays do
			f()
		end
		t.expect(r.get("Pop").Visible == false, "the pop fades")
		r.hud.render({ meter = 0.5, drafted = RaceTrack.DRAFT_AFTER - 0.5 })
		t.expect(r.get("Slip").Visible == false and r.get("Streak").Visible, "drafting streams")
		r.hud.render({ meter = 0.5, drafted = RaceTrack.DRAFT_AFTER })
		t.expect(r.get("Slip").Visible, "the chip lights at DRAFT_AFTER")
		r.hud.step(0.45)
		t.expect((r.get("Streak").Position.Y.Scale or 0) > 0, "the streak runs")
	end)
end
