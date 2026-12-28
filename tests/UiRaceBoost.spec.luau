-- UiRaceBoost (#1853 R3, relayout #1862): the round BOOST on the jump arc, the meter
-- as a ring of ticks (cost tick marked), the ring pop, the slip chip, the key glyph
-- on non-touch, and render(nil) hiding.
local FakeUi = require("./FakeUi")
local RaceBoost = require("../templates/simulator/src/client/ui/RaceBoost")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(touch: boolean?)
	local rbx, made = FakeUi.world()
	local delays, counts = {}, { boosts = 0 }
	local hud = RaceBoost.new({
		rbx = rbx,
		theme = Theme,
		S = RaceTrack,
		layer = function()
			return {}
		end,
		phone = true,
		touch = touch or false,
		gamepad = false,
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
	return { hud = hud, delays = delays, counts = counts, get = get }
end

return function(t)
	t.test("the round button, the meter ring and the dim under cost", function()
		local r = rig()
		local boost = r.get("Boost")
		t.expect(boost.Size.X.Offset == RaceBoost.SIZE, "the 0.15 vh face")
		local ticks = 0
		for i = 1, RaceBoost.TICKS do
			if r.get(`Tick{i}`) then
				ticks += 1
			end
		end
		t.expect(ticks == RaceBoost.TICKS, "a tick per ring segment")
		r.hud.render({ meter = 0, drafted = 0 })
		t.expect(r.get("RaceBoost").Visible == true, "the arc shows racing")
		t.expect(boost.TextTransparency > 0, "dimmed under cost")
		t.expect(r.get("Tick1").BackgroundTransparency > 0.5, "empty ring")
		r.hud.render({ meter = RaceTrack.BOOST.cost, drafted = 0 })
		t.expect(boost.TextTransparency == 0, "lit at cost")
		t.expect(r.get("Tick5").BackgroundTransparency == 0, "the cost tick is lit")
		t.expect(r.get("Tick6").BackgroundTransparency > 0.5, "past cost stays dark")
		boost.Activated:Fire()
		t.expect(r.counts.boosts == 1, "the button sends the boost intent")
		r.hud.render(nil)
		t.expect(r.get("RaceBoost").Visible == false, "render(nil) hides")
	end)

	t.test("the pop, the slip chip, the draft pulse and the glyph", function()
		local r = rig()
		t.expect(r.get("Glyph").Visible == true, "the key shows off touch")
		t.expect(r.get("Glyph").Text == "SPACE", "the keyboard glyph")
		r.hud.render({ meter = 1, drafted = RaceTrack.DRAFT_AFTER })
		t.expect(r.get("Slip").Visible == true, "SLIPSTREAM at DRAFT_AFTER")
		r.hud.ring()
		t.expect(r.get("Pop").Visible == true, "the ring pops a +")
		r.hud.step(0)
		local before = r.get("Tick1").BackgroundTransparency
		r.hud.step(0.5)
		t.expect(r.get("Tick1").BackgroundTransparency ~= before, "lit ticks stream while drafting")
		for _, f in r.delays do
			f()
		end
		t.expect(r.get("Pop").Visible == false, "the pop fades")
		local touch = rig(true)
		t.expect(touch.get("Glyph").Visible == false, "no glyph on touch")
	end)
end
