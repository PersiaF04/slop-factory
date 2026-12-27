-- The Goals board's paper-cut icons (#1178): one per goal kind, cut from Theme tokens that read
-- on their medallion, and every shape kept on the coin.
local GoalBoard = require("../templates/simulator/src/shared/GoalBoard")
local GoalIcons = require("../templates/simulator/src/shared/GoalIcons")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("every goal kind has a medallion token and at least three cut shapes", function()
		for _, kind in GoalBoard.KINDS do
			t.expect(Theme.base[GoalIcons.TONE[kind]] ~= nil, `{kind}'s medallion token`)
			t.expect(#GoalIcons.shapes(kind) >= 3, `{kind} has a cut-out icon`)
		end
		t.expect(
			GoalIcons.shapes("mystery") == GoalIcons.SHAPES.index,
			"an unknown kind draws the book"
		)
	end)

	t.test("shapes are cut from tokens that differ from their medallion", function()
		for kind, shapes in GoalIcons.SHAPES do
			for i, piece in shapes do
				t.expect(Theme.base[piece.tone] ~= nil, `{kind}[{i}] is a Theme token`)
				t.expect(piece.tone ~= GoalIcons.TONE[kind], `{kind}[{i}] reads on its medallion`)
			end
		end
	end)

	t.test("every shape, rotated, stays on its medallion", function()
		local square = { x = 0.5, y = 0.5, w = 0.4, h = 0.2, r = 90, tone = "ink" }
		local ex, ey = GoalIcons.extent(square)
		t.expect(
			math.abs(ex - 0.1) < 1e-9 and math.abs(ey - 0.2) < 1e-9,
			"a quarter turn swaps w and h"
		)
		for kind, shapes in GoalIcons.SHAPES do
			for i, piece in shapes do
				local x, y = GoalIcons.extent(piece)
				local inside = piece.x - x >= 0.05
					and piece.x + x <= 0.95
					and piece.y - y >= 0.05
					and piece.y + y <= 0.95
				t.expect(inside, `{kind}[{i}] stays inside the medallion`)
			end
		end
	end)
end
