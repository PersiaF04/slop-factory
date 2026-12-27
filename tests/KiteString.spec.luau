-- The kite string's shape (#1143): wind from the streak and passing gusts, sag that tightens
-- with wind, tugs that stack and cap, and wind motes inside the particle budget.
local fs = require("@lune/fs")
local KiteString = require("../templates/simulator/src/shared/KiteString")

return function(t)
	local T = KiteString.TUNING

	t.test("the wind reads the streak and swells as a gust passes overhead", function()
		t.expect(KiteString.wind(0, nil) == T.calm, "calm with no streak and no gust")
		t.expect(KiteString.wind(nil, nil) == T.calm, "a missing attribute reads calm")
		t.expect(KiteString.wind(6, nil) > KiteString.wind(2, nil), "a longer streak blows harder")
		local over, edge = KiteString.wind(0, 0), KiteString.wind(0, 0.9)
		t.expect(math.abs(over - (T.calm + T.swell)) < 1e-9, "full swell right overhead")
		t.expect(edge > T.calm and edge < over, "a gust at the edge of its sweep swells less")
		t.expect(KiteString.wind(0, -1) == T.calm, "nothing as it comes in")
		t.expect(KiteString.wind(1000, 0) == 1, "never past a gale")
		t.expect(T.follow > 0, "a drawn string eases toward a new wind")
	end)

	t.test("a calm string sags and a strong wind pulls it nearly straight", function()
		local calm, gale = KiteString.shape(0, 0, 30), KiteString.shape(1, 0, 30)
		t.expect(math.abs(calm.sag - 30 * T.slack) < 1e-9, "the calm sag")
		t.expect(math.abs(gale.sag - 30 * T.taut) < 1e-9, "the gale sag")
		t.expect(gale.sag > 0, "never a dead-straight rod")
		t.expect(gale.width > calm.width, "a taut string reads a touch bolder")
		local long = KiteString.shape(0, 0, 60)
		t.expect(long.sag > calm.sag, "a longer string hangs lower")
		t.expect(KiteString.shape(0, 0, -5).sag == 0, "no negative length")
		t.expect(T.trail > 0 and T.trail <= 0.5, "the tail's Trail has a short lifetime")
	end)

	t.test("a tug tightens the string, stacks and caps", function()
		local held = KiteString.tug(0, 0.5)
		t.expect(held == 0.5, "one tug")
		t.expect(KiteString.shape(0.35, held, 30).sag < KiteString.shape(0.35, 0, 30).sag, "taut")
		t.expect(KiteString.tug(held, 0.4) == 0.9, "tugs stack")
		t.expect(KiteString.tug(0.9, 5) == T.tugCap, "capped")
		t.expect(KiteString.tug(0, -1) == 0, "a negative tug does nothing")
		local pinned = KiteString.shape(1, 1, 30)
		t.expect(pinned.sag == KiteString.shape(1, 0, 30).sag, "a gale plus a tug stays capped")
	end)

	t.test(
		"a frame gates the streamer first, shapes new strings and tugs only with juice",
		function()
			local far = T.far + 1
			local off = KiteString.frame(false, false, far, true)
			t.expect(
				not off.streamer and not off.update,
				"a distant string still stops its streamer"
			)
			t.expect(KiteString.frame(true, false, far, true).streamer, "and restarts it")
			t.expect(
				KiteString.frame(true, false, far, false).update,
				"a new distant kite is shaped"
			)
			t.expect(KiteString.frame(true, false, T.far, true).update, "near ones keep updating")
			t.expect(KiteString.frame(true, true, far * 10, true).update, "your own always does")
			t.expect(KiteString.frame(true, true, 0, true).tugged, "your tug, with juice")
			t.expect(
				not KiteString.frame(false, true, 0, true).tugged,
				"no tug when low end or gated"
			)
			t.expect(not KiteString.frame(true, false, 0, true).tugged, "never on another's string")
		end
	)

	t.test("wind motes stay inside the budget and turn off with effects", function()
		local gale, calm = KiteString.motes(1, true), KiteString.motes(0.35, true)
		t.expect(gale.rate == T.motes and gale.rate <= 8, "at most 8 a second")
		t.expect(calm.rate < gale.rate and calm.speed < gale.speed, "fewer and slower at calm")
		t.expect(KiteString.motes(1, false).rate == 0, "off under Lite or reduced motion")
		t.expect(KiteString.motes(5, true).rate == T.motes, "clamped")
		t.expect(KiteString.motes(1, false, 8).clear, "turning off clears the motes in flight")
		t.expect(not KiteString.motes(1, false, 0).clear, "already off: nothing to clear")
		t.expect(not KiteString.motes(1, true, 8).clear, "still on: they keep flying")
		t.expect(not KiteString.motes(1, true).clear and KiteString.motes(0, true, 3).clear, "calm")
	end)

	t.test("KiteWorld strings kites in every place; Kite Rush's rig names the pieces", function()
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local mount = string.find(client, "require(script.KiteWorld).mount(Device)", 1, true)
		local afk = string.find(client, "afkPlaceId == game.PlaceId", 1, true)
		t.expect(mount and afk and mount < afk, "mounted before the AFK and dune places return")
		t.expect(string.find(client, "kite = require(script.KiteWorld).use(motion)", 1, true))
		t.expect(string.find(client, "require(script.WindMotes).mount(motion, Device)", 1, true))
		local rig = fs.readFile("games/kite-rush/client/PlayerKites.client.luau")
		t.expect(not string.find(rig, 'Instance.new("Beam")', 1, true), "one string, KiteWorld's")
		t.expect(string.find(rig, 'model:SetAttribute("Flyer", player.UserId)', 1, true))
		t.expect(string.find(rig, '"KiteGrip"', 1, true) and string.find(rig, '"Knot"', 1, true))
		t.expect(string.find(rig, '"TailTip"', 1, true), "the tail's last bow streams the Trail")
	end)

	t.test("KiteWorld strings kites in every place; Kite Rush's rig names the pieces", function()
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local mount = string.find(client, "require(script.KiteWorld).mount(Device)", 1, true)
		local afk = string.find(client, "afkPlaceId == game.PlaceId", 1, true)
		t.expect(mount and afk and mount < afk, "mounted before the AFK and dune places return")
		t.expect(string.find(client, "kite = require(script.KiteWorld).use(motion)", 1, true))
		local rig = fs.readFile("games/kite-rush/client/PlayerKites.client.luau")
		t.expect(not string.find(rig, 'Instance.new("Beam")', 1, true), "one string, KiteWorld's")
		t.expect(string.find(rig, 'model:SetAttribute("Flyer", player.UserId)', 1, true))
		t.expect(string.find(rig, '"KiteGrip"', 1, true) and string.find(rig, '"Knot"', 1, true))
	end)
end
