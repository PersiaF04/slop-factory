-- Kite Dive's result card (#1167): grade, rings and pay from the server's "end", the board
-- refreshed when it lands after, Theme text at a fixed size never under 14 on phones, a 44 pt
-- tap that closes it, and an auto-close that never hides a newer result.
local DiveCard = require("../templates/simulator/src/client/ui/DiveCard")
local DivePaper = require("../templates/simulator/src/client/ui/DivePaper")
local DiveScore = require("../templates/simulator/src/shared/DiveScore")
local FakeUi = require("./FakeUi")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local rbx, made, instance = FakeUi.world()
	local panels, timers, w = instance("ScreenGui"), {}, { closed = 0 }
	w.card = DiveCard.new({
		text = DiveScore.TEXT,
		rbx = rbx,
		Theme = Theme,
		phone = function()
			return true
		end,
		slots = Slots,
		fit = function(node, slot)
			node.slot = slot
		end,
		layer = function(name)
			assert(name == "Panels", name)
			return panels
		end,
		motion = {
			open = function() end,
			close = function(_, done)
				w.closed += 1
				done()
			end,
		},
		abbreviate = function(n)
			return `{n}`
		end,
		currency = "Breeze",
		Paper = DivePaper,
		delay = function(_, fn)
			table.insert(timers, fn)
		end,
	})
	w.made, w.timers, w.panels = made, timers, panels
	w.node = FakeUi.all(made, "TextButton")[1]
	function w.lines()
		local out = {}
		for _, row in FakeUi.all(made, "TextLabel") do
			if row.Text ~= "" then
				table.insert(out, row.Text)
			end
		end
		return table.concat(out, "\n")
	end
	return w
end

local RESULT = { grade = "perfect", rings = 5, of = 6, landed = true, breeze = 240 }

return function(t)
	t.test("the result, then the board when it lands, on Theme text at phone size", function()
		local w = rig()
		t.expect(w.node.Parent == w.panels and w.node.slot == Slots.diveCard, "Panels, its slot")
		t.expect(not w.node.Visible, "hidden until a dive ends")
		w.card.result(RESULT)
		t.expect(w.node.Visible, "open")
		local lines = w.lines()
		t.expect(string.find(lines, "Perfect flare!", 1, true), lines)
		t.expect(string.find(lines, "Rings 5/6", 1, true), lines)
		t.expect(string.find(lines, "On target! +240 Breeze", 1, true), lines)
		w.card.board({ { name = "ana", score = 1150 }, { name = "bo", score = 400 } })
		lines = w.lines()
		t.expect(string.find(lines, "1. ana · 1150\n2. bo · 400", 1, true), lines)
		for _, row in FakeUi.all(w.made, "TextLabel") do
			t.expect(row.TextSize >= 14 and not row.TextScaled, "fixed text, 14+ on phones")
		end
		w.card.result({ grade = "late", rings = 0, of = 6, landed = false, breeze = 3 })
		t.expect(string.find(w.lines(), "Off target · +3 Breeze", 1, true), w.lines())
	end)

	t.test("a 44 pt tap closes it; the timer never hides a newer result", function()
		local w = rig()
		local floor = FakeUi.all(w.made, "UISizeConstraint")[1]
		t.expect(floor.MinSize.X >= 44 and floor.MinSize.Y >= 44, "44 pt")
		w.card.result(RESULT)
		w.card.result(table.clone(RESULT))
		w.timers[1]()
		t.expect(w.node.Visible, "the first timer leaves the newer card up")
		w.timers[2]()
		t.expect(not w.node.Visible, "its own timer closes it")
		w.card.result(RESULT)
		w.node.Activated:Fire()
		t.expect(w.closed == 1 and not w.node.Visible, "tapped closed through Motion")
		w.card.board({})
		t.expect(not w.node.Visible, "a board update never opens it")
	end)
end
