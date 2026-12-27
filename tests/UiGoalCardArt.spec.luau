-- GoalCardArt (#1178): a Goals card's chrome under the Lune roblox fake, with fixed text no
-- smaller than 14, a 44 pt Go and the tilted stamp, and a medallion cut from GoalIcons.
local roblox = require("@lune/roblox")
local Art = require("../templates/simulator/src/client/ui/GoalCardArt")
local GoalIcons = require("../templates/simulator/src/shared/GoalIcons")
local Rules = require("../templates/simulator/src/shared/Rules")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("the card's chrome: fixed text, a 44 pt Go and the tilted stamp", function()
		local env = { rbx = roblox, theme = Theme, phone = true }
		local p = Art.build(env, Rules.GOAL_TEXT)
		t.expect(p.root.Size.Y.Offset == Art.HEIGHT and p.face.Parent == p.root, "a card")
		t.expect(p.title.TextSize >= 14 and not p.title.TextScaled, "fixed text, never below 14")
		t.expect(p.go.Text == Rules.GOAL_TEXT.go and p.go.UISizeConstraint.MinSize.Y >= 44)
		t.expect(p.stamp.Text == Rules.GOAL_TEXT.done and p.stamp.Rotation == Art.TILT, "the stamp")
		t.expect(#p.cuts == Art.CUTS and p.fill.Parent.Name == "Bar", "cuts and the bar")
		for _, kind in { "rebirth", "egg" } do
			Art.paint(env, p, GoalIcons, kind)
			local shapes, shown = GoalIcons.shapes(kind), 0
			for i, cut in p.cuts do
				shown += if cut.Visible then 1 else 0
				t.expect(not shapes[i] or cut.Rotation == shapes[i].r, `{kind} cut {i} turned`)
			end
			t.expect(shown == #shapes, `{kind}: every shape cut, the rest hidden`)
			t.expect(
				p.medal.BackgroundColor3 == roblox.Color3.fromHex(Theme.base[GoalIcons.TONE[kind]])
			)
		end
	end)
end
