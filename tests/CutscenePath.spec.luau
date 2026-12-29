-- CutscenePath (#1215): path timing, easing, captions, the reduced cut, the saved ids, and the
-- intro and zone unlock paths.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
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
	{ at = v(-600, 120, 0), name = "Jelly Canopy" },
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
			"PARK_PAD studs in front of the blocker"
		)
		t.expect(parked.y == 0 and parked.z == 0, "on the same ray")
		local clamped = CutscenePath.park(look, eye, 3)
		t.expect(clamped.x == CutscenePath.PARK_MIN, "never inside PARK_MIN")
		local off = CutscenePath.park(look, v(100, 0, 100), 50)
		local d = (off.x ^ 2 + off.z ^ 2) ^ 0.5
		t.expect(math.abs(d - (50 - CutscenePath.PARK_PAD)) < 1e-6, "angled ray too")
		t.expect(CutscenePath.park(look, look, 50) == look, "a degenerate ray is left alone")
	end)

	t.test("outside pushes an eye out of a stamped box along the approach (#1569)", function()
		local box = { centre = v(0, 0, 0), size = v(10, 10, 10), top = 5 }
		local eye = CutscenePath.outside(v(0, 0, 0), v(0, 0, -100), { box })
		t.expect(eye.z > 5, "inside -> out the far face")
		t.expect(math.abs(eye.z - (5 + CutscenePath.PARK_PAD)) < 1e-6, "PARK_PAD past the face")
		local clear = CutscenePath.outside(v(0, 0, -50), v(0, 0, -100), { box })
		t.expect(clear.z == -50, "an outside eye stays")
		local edge = CutscenePath.outside(v(0, 0, 6), v(0, 0, -100), { box })
		t.expect(edge.z == 6, "just outside stays")
	end)

	t.test("parked key eyes keep CLEAR studs off each island's bounding box (hand map)", function()
		local shipped =
			roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
		-- Lune reads the saved pivot by this name; it has no GetBoundingBox, so each
		-- zone model's bounds come from its parts (matching the server's stamp)
		local boxes, ats = {}, {}
		for _, zone in shipped.Zones:GetChildren() do
			zone.WorldPivot = zone.WorldPivotData
			local n = tonumber(zone.Name:match("^(%d+)_"))
			if n then
				local lo, hi = v(1e9, 1e9, 1e9), v(-1e9, -1e9, -1e9)
				for _, part in zone:GetDescendants() do
					if part:IsA("BasePart") then
						local p, s = part.CFrame.Position, part.Size / 2
						lo.x = math.min(lo.x, p.X - s.X)
						lo.y = math.min(lo.y, p.Y - s.Y)
						lo.z = math.min(lo.z, p.Z - s.Z)
						hi.x = math.max(hi.x, p.X + s.X)
						hi.y = math.max(hi.y, p.Y + s.Y)
						hi.z = math.max(hi.z, p.Z + s.Z)
					end
				end
				boxes[n] = { lo = lo, hi = hi }
			end
		end
		for _, part in shipped:GetDescendants() do
			if part:IsA("BasePart") and part:HasTag("ZoneSpawn") then
				local n, p = part:GetAttribute("zone"), part.CFrame.Position
				local lo, hi = boxes[n].lo, boxes[n].hi
				ats[n] = v(p.X, p.Y, p.Z)
				-- what the server's CutsceneCentre_/Size_/Top_ stamps hand the client
				ats[n].box = {
					centre = v((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2),
					size = v(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z),
					top = hi.y,
				}
			end
		end
		local function gap(p, box)
			local dx = math.max(box.lo.x - p.x, 0, p.x - box.hi.x)
			local dy = math.max(box.lo.y - p.y, 0, p.y - box.hi.y)
			local dz = math.max(box.lo.z - p.z, 0, p.z - box.hi.z)
			return (dx * dx + dy * dy + dz * dz) ^ 0.5
		end
		local hub = v(0, 100, 300)
		local home = { eye = v(0, 120, 340), look = hub }
		-- every parked island eye: each zone's glide-in key and the intro's keys
		local eyes = {}
		for n, at in ats do
			table.insert(eyes, CutscenePath.zone(`z{n}`, `z{n}`, at, home).keys[3].eye)
		end
		local islands = {}
		for n, at in ats do
			table.insert(islands, { at = at, name = `z{n}` })
		end
		table.sort(islands, function(a, b) -- nearest first, like the client's queue
			return (a.at.x - hub.x) ^ 2 + (a.at.z - hub.z) ^ 2
				< (b.at.x - hub.x) ^ 2 + (b.at.z - hub.z) ^ 2
		end)
		local intro = CutscenePath.intro(hub, islands, home)
		for i = 3, #intro.keys - 1 do -- after open + welcome, before the home leg
			table.insert(eyes, intro.keys[i].eye)
		end
		for _, eye in eyes do
			for n, box in boxes do
				local g = gap(eye, box)
				t.expect(
					g >= CutscenePath.CLEAR - 1e-3,
					`eye ({eye.x},{eye.y},{eye.z}) is {g} studs from island {n}`
				)
			end
		end
	end)
end
