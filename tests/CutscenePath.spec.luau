-- CutscenePath (#1215): path timing, easing, captions, the reduced cut, the saved ids, and the
-- intro and zone unlock paths.
local CutscenePath = require("../templates/simulator/src/shared/CutscenePath")

local function v(x, y, z)
	return { x = x, y = y, z = z }
end
local HUB = v(0, 0, 0)
local PATH = {
	id = "test",
	keys = {
		{ t = 0, eye = v(0, 100, 0), look = HUB },
		{ t = 2, eye = v(0, 50, 0), look = HUB, caption = "Hello" },
		{
			t = 5,
			eye = v(30, 20, 0),
			look = v(30, 0, 0),
			ease = "Linear",
			caption = "Ready",
			title = "New",
		},
	},
	hold = 1,
}
local HOME = { eye = v(0, 10, 20), look = HUB }
local ISLANDS = {
	{ at = v(300, 40, 0), name = "Windy Cliffs" },
	{ at = v(0, 80, 500), name = "Storm Peak" },
	{ at = v(-600, 120, 0), name = "Crystal Canopy" },
	{ at = v(0, 160, -800), name = "Spaghetti Reef" },
}

return function(t)
	t.test("eases start at 0, end at 1 and Cut holds until the leg ends", function()
		for _, name in CutscenePath.EASES do
			t.expect(CutscenePath.ease(name, 0) == 0, `{name} starts at 0`)
			t.expect(CutscenePath.ease(name, 1) == 1, `{name} ends at 1`)
			t.expect(CutscenePath.ease(name, 2) == 1, `{name} clamps past the end`)
		end
		t.expect(math.abs(CutscenePath.ease("Sine", 0.5) - 0.5) < 1e-9, "Sine is symmetric")
		t.expect(CutscenePath.ease("Quad", 0.25) < 0.25, "Quad starts slow")
		t.expect(CutscenePath.ease("Cut", 0.99) == 0, "Cut never glides")
	end)

	t.test(
		"sampling glides between keys, captions lead to their key, and ends after the hold",
		function()
			t.expect(CutscenePath.validate(PATH))
			t.expect(CutscenePath.duration(PATH) == 6)
			local start = CutscenePath.sample(PATH, 0)
			t.expect(start.eye.y == 100 and not start.done and start.caption == "Hello")
			local mid = CutscenePath.sample(PATH, 1)
			t.expect(math.abs(mid.eye.y - 75) < 1e-9, "Sine is halfway at half time")
			local linear = CutscenePath.sample(PATH, 3.5)
			t.expect(math.abs(linear.eye.x - 15) < 1e-9 and math.abs(linear.look.x - 15) < 1e-9)
			t.expect(
				linear.caption == "Ready" and linear.title == "New",
				"the caption leads to its key"
			)
			t.expect(not CutscenePath.sample(PATH, 5.99).done, "still holding")
			local over = CutscenePath.sample(PATH, 6)
			t.expect(over.done and over.eye.x == 30, "done after the hold, on the last key")
		end
	)

	t.test("reduced motion keeps beats and captions but cuts", function()
		local path = CutscenePath.reduced(PATH)
		t.expect(CutscenePath.validate(path))
		t.expect(CutscenePath.duration(path) == CutscenePath.duration(PATH), "the same length")
		local first = CutscenePath.sample(path, 1.9)
		t.expect(first.eye.y == 100 and first.caption == "Hello", "no glide: the first shot holds")
		t.expect(CutscenePath.sample(path, 2).eye.y == 50, "then a hard cut")
		t.expect(PATH.keys[3].ease == "Linear", "the original path is untouched")
	end)

	t.test("validate rejects bad paths; ids list the intro and every paid zone", function()
		t.expect(not CutscenePath.validate({ id = "x", keys = {}, hold = 0 }))
		local late = { { t = 1, eye = HUB, look = HUB } }
		t.expect(not CutscenePath.validate({ id = "x", keys = late, hold = 0 }))
		local back = { { t = 0, eye = HUB, look = HUB }, { t = 0, eye = HUB, look = HUB } }
		t.expect(not CutscenePath.validate({ id = "x", keys = back, hold = 0 }))
		local odd =
			{ { t = 0, eye = HUB, look = HUB }, { t = 1, eye = HUB, look = HUB, ease = "Wobble" } }
		t.expect(not CutscenePath.validate({ id = "x", keys = odd, hold = 0 }))
		t.expect(not CutscenePath.validate({
			id = "x",
			keys = { { t = 0, eye = HUB, look = HUB } },
			hold = -1,
		}))
		local ids = CutscenePath.ids({ zones = { { id = "meadow" }, { id = "cliffs" } } })
		t.expect(#ids == 2 and ids[1] == "intro" and ids[2] == "zone_cliffs")
	end)

	t.test(
		"the intro flies past at most ISLANDS islands and lands on the camera's own view",
		function()
			local path = CutscenePath.intro(HUB, ISLANDS, HOME)
			t.expect(CutscenePath.validate(path))
			t.expect(path.id == "intro")
			t.expect(
				#path.keys == 2 + CutscenePath.ISLANDS + 1,
				"open, welcome, three islands, home"
			)
			local T = CutscenePath.TIMING
			local legs = T.open + (CutscenePath.ISLANDS + 1) * T.leg
			t.expect(
				math.abs(CutscenePath.duration(path) - (legs + CutscenePath.HOLD.intro)) < 1e-9
			)
			local last = path.keys[#path.keys]
			t.expect(
				last.eye == HOME.eye and last.look == HOME.look,
				"hands back where the camera is"
			)
			t.expect(last.caption == CutscenePath.TEXT.ready, "ends on your kite")
			local cliffs = path.keys[3]
			t.expect(cliffs.caption == string.format(CutscenePath.TEXT.ahead, "Windy Cliffs"))
			t.expect(
				cliffs.look == ISLANDS[1].at and cliffs.eye.x < 300,
				"short of it, looking at it"
			)
			t.expect(cliffs.eye.y > ISLANDS[1].at.y, "from above")
			local none = CutscenePath.intro(HUB, {}, HOME)
			t.expect(CutscenePath.validate(none))
			t.expect(#none.keys == 3, "no islands left: the hub sweep, then home")
		end
	)

	t.test("a zone unlock rises, glides to the island and shows its name card", function()
		local island = v(400, 60, 0)
		local path = CutscenePath.zone("cliffs", "Windy Cliffs", island, HOME)
		t.expect(CutscenePath.validate(path))
		t.expect(path.id == CutscenePath.zoneId("cliffs"))
		t.expect(CutscenePath.sample(path, 0).eye.z == HOME.eye.z, "starts where the camera is")
		local top = CutscenePath.sample(path, CutscenePath.TIMING.rise)
		t.expect(top.eye.y == HOME.eye.y + 60, "up through the clouds first")
		local card = CutscenePath.sample(path, CutscenePath.duration(path) - 0.01)
		t.expect(card.caption == "Windy Cliffs" and card.title == CutscenePath.TEXT.unlocked)
		t.expect(
			card.eye.x < island.x and card.look.x == island.x,
			"parked short of it, looking at it"
		)
		t.expect(CutscenePath.sample(path, CutscenePath.duration(path)).done)
	end)

	t.test("the letterbox eases in and out over the path and snaps when reduced", function()
		local function ease(f)
			return f
		end
		t.expect(CutscenePath.letterbox(PATH, 0, 0.5, ease) == 0, "closed at the start")
		t.expect(CutscenePath.letterbox(PATH, 0.25, 0.5, ease) == 0.5, "half in")
		t.expect(CutscenePath.letterbox(PATH, 3, 0.5, ease) == 1, "shut through the middle")
		t.expect(CutscenePath.letterbox(PATH, 5.75, 0.5, ease) == 0.5, "half out")
		t.expect(CutscenePath.letterbox(PATH, 6, 0.5, ease) == 0, "gone once done")
		t.expect(CutscenePath.letterbox(PATH, 0, 0.5, ease, true) == 1, "reduced: snapped")
		local card = CutscenePath.sample(PATH, 4)
		t.expect(CutscenePath.text(card) == "New\nReady", "a name card stacks its title")
		t.expect(CutscenePath.text(CutscenePath.sample(PATH, 1)) == "Hello")
	end)

	t.test("lookPoints lists each leg's look point once, in leg order (#1569)", function()
		local points = CutscenePath.lookPoints(PATH)
		t.expect(#points == 2, "two keys on the hub dedupe")
		t.expect(points[1] == HUB and points[2].x == 30, "in key order")

		local path = CutscenePath.intro(HUB, ISLANDS, { eye = v(0, 10, 20), look = v(9, 9, 9) })
		local pts = CutscenePath.lookPoints(path)
		t.expect(#pts == 5, "hub + 3 of the 4 islands + home")
		t.expect(pts[1] == HUB and pts[2] == ISLANDS[1].at and pts[4] == ISLANDS[3].at)
		t.expect(pts[5].x == 9 and pts[5].y == 9, "the last leg looks back home")

		local unlock = CutscenePath.zone("cliffs", "Windy Cliffs", ISLANDS[1].at, HOME)
		local zp = CutscenePath.lookPoints(unlock)
		t.expect(#zp == 2 and zp[2] == ISLANDS[1].at, "the island once, though two keys look at it")
	end)

	t.test("park pulls the eye short of a hit and never inside PARK_MIN (#1569)", function()
		local look, eye = v(0, 0, 0), v(100, 0, 0)
		t.expect(CutscenePath.park(look, eye, nil).x == 100, "a clear ray keeps the eye")
		local parked = CutscenePath.park(look, eye, 40)
		t.expect(
			math.abs(parked.x - (40 - CutscenePath.PARK_PAD)) < 1e-6,
			"4 studs in front of the blocker"
		)
		t.expect(parked.y == 0 and parked.z == 0, "on the same ray")
		local clamped = CutscenePath.park(look, eye, 3)
		t.expect(clamped.x == CutscenePath.PARK_MIN, "never inside PARK_MIN")
		local off = CutscenePath.park(look, v(100, 0, 100), 50)
		local d = (off.x ^ 2 + off.z ^ 2) ^ 0.5
		t.expect(math.abs(d - (50 - CutscenePath.PARK_PAD)) < 1e-6, "angled ray too")
		t.expect(CutscenePath.park(look, look, 50) == look, "a degenerate ray is left alone")
	end)
end
