-- KiteSail (#1136): the kite button's pure rules. The crinkle cue falls back to click, a
-- disabled kite keeps its brightness but loses its hue, and its dashed rim leaves the corners.
local KiteSail = require("../templates/simulator/src/shared/KiteSail")

return function(t)
	t.test("the crinkle cue plays once the game has it, else the click", function()
		t.expect(KiteSail.cue(function(cue)
			return cue == "crinkle"
		end) == "crinkle")
		t.expect(KiteSail.cue(function()
			return false
		end) == "click")
	end)

	t.test("grey drains the hue and keeps the luma", function()
		local r, g, b = KiteSail.grey(1, 0, 0, 1)
		t.expect(math.abs(r - g) < 1e-9 and math.abs(g - b) < 1e-9 and math.abs(r - 0.299) < 1e-9)
		local r0, g0 = KiteSail.grey(1, 0, 0, 0)
		t.expect(r0 == 1 and g0 == 0, "f = 0 leaves the colour alone")
	end)

	t.test("the dashed rim: n dashes per edge, each along one axis, every corner a gap", function()
		local dashes = KiteSail.dashes(3, 0.5)
		t.expect(#dashes == 12, "3 dashes on each of 4 edges")
		for _, d in dashes do
			local along, len = if d.w > 0 then d.x else d.y, d.w + d.h
			t.expect((d.w == 0) ~= (d.h == 0), "each dash runs along one axis")
			t.expect(along - len / 2 > 0 and along + len / 2 < 1, "corners are gaps")
			t.expect(d.x == 0 or d.x == 1 or d.y == 0 or d.y == 1, "on an edge")
		end
	end)
end
