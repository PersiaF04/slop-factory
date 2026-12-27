-- LoadingExit (#1427): Tap to play, the Skip timing and the exit style.
local roblox = require("@lune/roblox")
local LoadingExit = require("../templates/simulator/src/first/LoadingExit")
local Loading = require("../templates/simulator/src/first/Loading")

local CAP = 12
local function phase(elapsed: number, readyAt: number?, extra: any?): string
	local s = { elapsed = elapsed, readyAt = readyAt, cap = CAP }
	for k, v in extra or {} do
		s[k] = v
	end
	return LoadingExit.phase(s :: any)
end

return function(t)
	t.test("loading until ready, Tap to play, then it continues by itself", function()
		local auto = LoadingExit.AUTO_SECONDS
		t.expect(phase(2, nil) == "loading")
		t.expect(phase(4, 4) == "ready", "Tap to play once loaded")
		t.expect(phase(4 + auto - 0.01, 4) == "ready", "held for AUTO_SECONDS")
		t.expect(phase(4 + auto, 4) == "leave", "then continues on its own")
	end)

	t.test("the cap counts as ready, so a stuck asset still reaches Tap to play", function()
		t.expect(phase(CAP - 0.1, nil) == "loading")
		t.expect(phase(CAP, nil) == "ready")
		t.expect(phase(CAP + LoadingExit.AUTO_SECONDS, nil) == "leave")
	end)

	t.test("a tap or a skip leaves at once", function()
		t.expect(phase(4.5, 4, { tapped = true }) == "leave")
		t.expect(phase(6, nil, { skipped = true }) == "leave", "skip leaves before ready")
	end)

	t.test("Skip shows only while loading, from SKIP_SECONDS on", function()
		local at = LoadingExit.SKIP_SECONDS
		t.expect(not LoadingExit.skipShown(at - 0.1, "loading"), "not before its wait")
		t.expect(LoadingExit.skipShown(at, "loading"))
		t.expect(not LoadingExit.skipShown(at + 1, "ready"), "Tap to play replaces it")
	end)

	t.test("reduced motion gets the plain cross-fade, everyone else the wipe", function()
		t.expect(LoadingExit.style(true) == "fade" and LoadingExit.style(false) == "wipe")
	end)

	t.test("the screen has a hidden Tap to play and torn teeth on the sky's edge", function()
		local s = Loading.build(roblox, "Kite Rush", Loading.TIPS[1])
		t.expect(s.play.Parent == s.card and not s.play.Visible, "hidden until ready")
		t.expect(s.play.Text == Loading.TEXT.play, "its words come from TEXT")
		t.expect(s.play.Size.X.Offset >= 44 and s.play.Size.Y.Offset >= 44, "a 44 pt target")
		t.expect(#s.teeth == LoadingExit.TEETH, "one Frame per tooth")
		for _, tooth in s.teeth do
			t.expect(
				tooth.Parent.Name == "Sky" and tooth.Position.X.Scale == 1,
				"on the sky's edge"
			)
			t.expect(not tooth.Visible, "hidden until the wipe")
		end
	end)
end
