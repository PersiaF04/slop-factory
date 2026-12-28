-- TangleTrack (#1756 T3, #1827): the bar art builds the track, zone, core, marker, ghost,
-- two pips a side, the pop chip and the result line — all hidden/empty until driven, and
-- every text node sits on an opaque fill so TextInk keeps the ink dark.
local FakeUi = require("./FakeUi")
local TangleTrack = require("../templates/simulator/src/client/ui/TangleTrack")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("the track builds its parts, hidden until driven, on opaque fills", function()
		local rbx, made = FakeUi.world()
		local root = rbx.Instance.new("Frame")
		local a = TangleTrack.build(rbx, Theme, root)
		t.expect(
			a.track.ClassName == "Frame" and a.track.BackgroundTransparency == 0,
			"opaque track"
		)
		t.expect(a.zone and a.core and a.marker and a.ghost and a.result, "all parts")
		t.expect(a.pips.Me1 and a.pips.Me2 and a.pips.Rival1 and a.pips.Rival2, "four pips")
		for _, p in { a.ghost, a.pop, a.result, a.pips.Me1, a.pips.Rival2 } do
			t.expect(p.Visible == false, `{p.Name} starts hidden`)
		end
		local texts = 0
		for _, n in made do
			if n.ClassName == "TextLabel" then
				texts += 1
				t.expect(n.TextStrokeTransparency == 1, `{n.Name} carries no text stroke`)
			end
		end
		t.expect(texts == 2, "pop + result are the only labels")
	end)
end
