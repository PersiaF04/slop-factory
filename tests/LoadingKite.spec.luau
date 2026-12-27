-- LoadingKite (#1427): the loading screen's logo kite and the hero kite on a fluttering string.
local roblox = require("@lune/roblox")
local LoadingKite = require("../templates/simulator/src/first/LoadingKite")
local Loading = require("../templates/simulator/src/first/Loading")

local HERO = LoadingKite.HERO

return function(t)
	t.test("the string runs from the kite to the corner anchor at every moment", function()
		for _, s in { 0, 0.7, 3, 41 } do
			local points = LoadingKite.flutter(s, 10, HERO)
			t.expect(#points == 11, "n pieces need n + 1 points")
			t.expect(points[1][1] == HERO[1] and points[1][2] == HERO[2], "tied to the kite")
			local last = points[11]
			t.expect(math.abs(last[1] - LoadingKite.ANCHOR[1]) < 1e-9, "pinned at the anchor")
			t.expect(math.abs(last[2] - LoadingKite.ANCHOR[2]) < 1e-9)
		end
	end)

	t.test("the sway stays within FLUTTER of the straight line and moves with time", function()
		local still, later = LoadingKite.flutter(0, 10, HERO), LoadingKite.flutter(1, 10, HERO)
		local moved = false
		for i, p in later do
			local f = (i - 1) / 10
			local straight = HERO[1] + (LoadingKite.ANCHOR[1] - HERO[1]) * f
			t.expect(math.abs(p[1] - straight) <= LoadingKite.FLUTTER + 1e-9, `point {i} in bounds`)
			moved = moved or math.abs(p[1] - still[i][1]) > 1e-4
		end
		t.expect(moved, "the string flutters")
	end)

	t.test("bob tilts a few degrees and rises a little", function()
		for s = 0, 30, 0.5 do
			local tilt, rise = LoadingKite.bob(s)
			t.expect(math.abs(tilt) <= 6 and math.abs(rise) <= 0.012, `small at {s} s`)
		end
	end)

	t.test("lay sizes each piece to span its two points", function()
		local pieces = { roblox.Instance.new("Frame") }
		LoadingKite.lay(roblox, pieces, { { 0, 0 }, { 0.3, 0.4 } }, roblox.Vector2.new(100, 100))
		local p = pieces[1]
		t.expect(
			math.abs(p.Size.X.Offset - 51) < 1e-3,
			`50 px long plus the join ({p.Size.X.Offset})`
		)
		t.expect(math.abs(p.Position.X.Scale - 0.15) < 1e-5 and math.abs(p.Rotation - 53.13) < 0.01)
	end)

	t.test(
		"the loading screen carries the logo kite behind the title and the hero in the sky",
		function()
			local s = Loading.build(roblox, "Kite Rush", Loading.TIPS[1])
			local logo = s.kites.logo
			t.expect(
				logo.Parent == s.card and logo.ZIndex < s.card.Title.ZIndex,
				"behind the title"
			)
			t.expect(s.kites.hero.Parent.Name == "Sky", "the hero flies behind the card")
			t.expect(#s.kites.pieces == LoadingKite.SEGMENTS, "one Frame per string piece")
		end
	)
end
