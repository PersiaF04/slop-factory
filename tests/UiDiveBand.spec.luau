-- DiveBand (#1842 V3): the good/perfect zones map stud heights to strip shares, the marker
-- rides the height with the altitude readout beside it, the perfect zone lights inside the
-- 45–75 stud window and pulses once on entry (and again on re-entry), a higher drop raises
-- the strip's top on show(), and hide() drops the strip.
local FakeUi = require("./FakeUi")
local DiveBand = require("../templates/simulator/src/client/ui/DiveBand")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")

local SPEC = { height = 700, flare = { good = { 25, 120 }, perfect = { 45, 75 } } }

local function rig()
	local rbx, made = FakeUi.world()
	local pulses = {}
	local band = DiveBand.new({
		rbx = rbx,
		theme = Theme,
		spec = SPEC,
		fit = function(node, slot)
			node.slot = slot
		end,
		slots = Slots,
		layer = function()
			return {}
		end,
		phone = true,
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
	t.test("the zones map stud heights to strip shares, at the safe-area slot", function()
		local r = rig()
		local g, p = r.get("Good"), r.get("Perfect")
		t.expect(math.abs(g.Size.Y.Scale - 95 / 700) < 1e-6, "good band share")
		t.expect(math.abs(g.Position.Y.Scale - (1 - 120 / 700)) < 1e-6, "good band top")
		t.expect(math.abs(p.Size.Y.Scale - 30 / 700) < 1e-6, "perfect band share")
		t.expect(math.abs(p.Position.Y.Scale - (1 - 75 / 700)) < 1e-6, "perfect band top")
		t.expect(r.get("DiveBand").slot == Slots.diveBand, "fit inside the diveBand slot")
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

	t.test("the flare window lights inside 45-75 studs and the readout tracks", function()
		local r = rig()
		r.band.show()
		r.band.step(200)
		t.expect(r.get("Perfect").BackgroundTransparency == DiveBand.OFF, "dark above the window")
		r.band.step(75)
		t.expect(r.get("Perfect").BackgroundTransparency == DiveBand.ON, "lit at the window's top")
		r.band.step(45)
		t.expect(r.get("Perfect").BackgroundTransparency == DiveBand.ON, "lit at the window's foot")
		r.band.step(44)
		t.expect(r.get("Perfect").BackgroundTransparency == DiveBand.OFF, "dark below the window")
		local alt = r.get("Alt")
		r.band.step(350)
		t.expect(alt.Text == "350", "the readout shows the altitude")
		t.expect(
			math.abs(alt.Position.Y.Scale - 0.5) < 1e-6
				and alt:FindFirstChildOfClass("UITextSizeConstraint") ~= nil,
			"the readout rides the marker, 14px floor"
		)
		r.band.show(1400) -- a far site's drop (the spec's own height is 700)
		r.band.step(1400)
		t.expect(
			math.abs(r.get("Marker").Position.Y.Scale - 0) < 1e-6
				and alt.Text == "1400"
				and math.abs(r.get("Perfect").Position.Y.Scale - (1 - 75 / 1400)) < 1e-6,
			"a higher drop raises the top, zones remap"
		)
	end)
end
