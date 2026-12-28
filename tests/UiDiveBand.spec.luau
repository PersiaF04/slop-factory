-- DiveBand (#1842 V3): the good/perfect zones map stud heights to strip shares, the marker
-- rides the height, the perfect zone pulses once on entry (and again on re-entry), and
-- hide() drops the strip.
local FakeUi = require("./FakeUi")
local DiveBand = require("../templates/simulator/src/client/ui/DiveBand")
local Theme = require("../templates/simulator/src/shared/Theme")

local SPEC = { height = 700, flare = { good = { 25, 120 }, perfect = { 45, 75 } } }

local function rig()
	local rbx, made = FakeUi.world()
	local pulses = {}
	local band = DiveBand.new({
		rbx = rbx,
		theme = Theme,
		spec = SPEC,
		fit = function() end,
		slots = { diveBand = {} },
		layer = function()
			return {}
		end,
		motion = {
			scale = function(n)
				table.insert(pulses, n.Name)
			end,
		},
	})
	local function get(name: string)
		for _, n in made do
			if n.Name == name then
				return n
			end
		end
	end
	return { band = band, pulses = pulses, get = get }
end

return function(t)
	t.test("the zones map stud heights to strip shares", function()
		local r = rig()
		local g, p = r.get("Good"), r.get("Perfect")
		t.expect(math.abs(g.Size.Y.Scale - 95 / 700) < 1e-6, "good band share")
		t.expect(math.abs(g.Position.Y.Scale - (1 - 120 / 700)) < 1e-6, "good band top")
		t.expect(math.abs(p.Size.Y.Scale - 30 / 700) < 1e-6, "perfect band share")
		t.expect(math.abs(p.Position.Y.Scale - (1 - 75 / 700)) < 1e-6, "perfect band top")
	end)

	t.test("the marker rides the height and the perfect band pulses on entry", function()
		local r = rig()
		r.band.show()
		t.expect(r.band.step(400) == nil, "above the bands")
		r.band.step(350)
		t.expect(math.abs(r.get("Marker").Position.Y.Scale - 0.5) < 1e-6, "half the drop")
		t.expect(r.band.step(60) == "perfect" and #r.pulses == 1, "pulse on entry")
		t.expect(r.band.step(60) == "perfect" and #r.pulses == 1, "no pulse while inside")
		t.expect(r.band.step(30) == "good", "the good band")
		t.expect(r.band.step(60) == "perfect" and #r.pulses == 2, "re-entry pulses again")
		t.expect(r.band.step(10) == nil, "below the bands")
		r.band.hide()
		t.expect(r.get("DiveBand").Visible == false, "hidden")
	end)
end
