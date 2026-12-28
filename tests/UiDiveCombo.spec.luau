-- DiveCombo (#1842 V3): the ring chip bumps the combo on each ring (×1.25 a step), the
-- chime's pitch climbs through juice.sound, a gold ring pops the contract's points, a miss
-- breaks the combo back to ×1 (dimmed), and hide() drops the chip.
local FakeUi = require("./FakeUi")
local DiveCombo = require("../templates/simulator/src/client/ui/DiveCombo")
local DiveCourse = require("../templates/simulator/src/shared/DiveCourse")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local rbx, made = FakeUi.world()
	local sounds, delays = {}, {}
	local combo = DiveCombo.new({
		rbx = rbx,
		theme = Theme,
		S = DiveCourse,
		spec = { rings = { count = 9 } },
		fit = function() end,
		slots = { diveCombo = {} },
		layer = function()
			return {}
		end,
		phone = true,
		juice = {
			sound = function(cue, n)
				table.insert(sounds, { cue, n })
			end,
		},
		motion = { scale = function() end },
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
	return { combo = combo, sounds = sounds, delays = delays, get = get }
end

return function(t)
	t.test("rings bump the combo, the chime climbs, gold pops its points", function()
		local r = rig()
		r.combo.show()
		r.combo.ring(1, {})
		t.expect(r.get("DiveCombo").Text == "Rings 1/9 · ×1.2", "first bump")
		t.expect(r.sounds[1][1] == "ringChime" and r.sounds[1][2] == 1, "chime at combo 1")
		r.combo.ring(2, { gold = true })
		local want = string.format("+%d", DiveCourse.points(2, 9, true, false, 2))
		t.expect(r.get("Pop").Text == want and r.get("Pop").Visible, "gold pop")
		for _, f in r.delays do
			f()
		end
		t.expect(not r.get("Pop").Visible, "the pop fades")
		r.combo.ring(3, {})
		t.expect(r.get("DiveCombo").Text == "Rings 3/9 · ×1.8", "third bump")
	end)

	t.test("a miss breaks the combo to ×1, and hide() drops the chip", function()
		local r = rig()
		r.combo.show()
		r.combo.ring(4, {})
		r.combo.ring(5, {})
		r.combo.miss()
		t.expect(r.get("DiveCombo").Text == "Rings 5/9 · ×1.0", "combo breaks")
		t.expect(r.get("DiveCombo").TextTransparency > 0.5, "dimmed on the break")
		r.combo.ring(6, {})
		t.expect(r.get("DiveCombo").Text == "Rings 6/9 · ×1.2", "the next ring starts over")
		t.expect(r.get("DiveCombo").TextTransparency == 0, "ink restored")
		r.combo.hide()
		t.expect(r.get("DiveCombo").Visible == false, "hidden")
	end)
end
