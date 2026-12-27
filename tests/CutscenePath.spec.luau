-- CutscenePath (#1215): path timing, easing, captions, the reduced cut and the saved ids.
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
end
