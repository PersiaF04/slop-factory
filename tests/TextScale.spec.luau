-- TextScale (#1196): the Text size setting grows labels from 125 %, never moves one at 100 %,
-- and a TextScaled label's floor and ceiling never cross.
local TextScale = require("../templates/simulator/src/shared/TextScale")

return function(t)
	t.test("text size: untouched at 100 %, rounded up from there, floors never cross", function()
		t.expect(TextScale.size(18, 1) == 18 and TextScale.size(12, 1) == 12)
		t.expect(TextScale.size(18, 1.25) == 23 and TextScale.size(18, 1.5) == 27)
		local min, max = TextScale.bounds(1, 100, 1)
		t.expect(min == 1 and max == 100, "100 % keeps a TextScaled label's own bounds")
		min, max = TextScale.bounds(1, 100, 1.5)
		t.expect(min == 21 and max == 100, "lifted to the floor at the player's scale")
		min, max = TextScale.bounds(14, 16, 1.5)
		t.expect(min == 21 and max == 21, "the ceiling never sits under the floor")
		min = TextScale.bounds(24, 40, 1.25)
		t.expect(min == 24, "a label already above the floor keeps its own")
	end)
end
