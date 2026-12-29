-- UiRaceBoost (#1853 R3, relayout #1862): the round BOOST on the jump arc, the meter
-- as a ring of ticks (cost tick marked), the ring pop, the slip chip, the key glyph
-- on non-touch, and render(nil) hiding.
local FakeUi = require("./FakeUi")
local RaceBoost = require("../templates/simulator/src/client/ui/RaceBoost")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(touch: boolean?, jump: any?)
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
		jump = jump and function()
			return jump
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

	t.test("the button places and scales off the live jump button (#1902 R7)", function()
		local jump = {
			AbsolutePosition = { X = 1000, Y = 600 },
			AbsoluteSize = { X = 120, Y = 120 },
			Visible = true,
		}
		local r = rig(false, jump)
		r.hud.render({ meter = 0.5, drafted = 0 })
		local box, scale = r.get("RaceBoost"), r.get("Scale")
		local px = 120 * 0.75
		t.expect(
			math.abs(RaceBoost.SIZE * scale.Scale - px) < 0.01,
			`face is 0.75x the jump ({RaceBoost.SIZE * scale.Scale} >= 81)`
		)
		t.expect(
			box.Parent ~= jump
				and math.abs(box.Position.X.Offset - (jump.AbsolutePosition.X - px / 2 - 8)) < 0.01
				and box.Position.Y.Offset < jump.AbsolutePosition.Y,
			"stays in our own ScreenGui, left of and above the jump (#1902 R16)"
		)
		local none = rig(false) -- no jump: the scale-anchored arc spot, never stale px
		none.hud.render({ meter = 0.5, drafted = 0 })
		local nb = none.get("RaceBoost")
		t.expect(
			nb.Position.X.Scale == 1 and nb.Position.X.Offset == -150,
			"no jump keeps the scale-anchored arc spot"
		)
		local small = rig(false, { -- the A06's 70 px jump: inside the vh band
			AbsolutePosition = { X = 600, Y = 240 },
			AbsoluteSize = { X = 70, Y = 70 },
			Visible = true,
		})
		small.hud.render({ meter = 0.5, drafted = 0 })
		local face = RaceBoost.SIZE * small.get("Scale").Scale
		t.expect(face >= 44 and face <= 70, `phone jump keeps the vh band ({face})`)
	end)
end
