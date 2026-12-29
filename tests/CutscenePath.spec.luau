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
	{ at = v(300, 40, 0), name = "Windy Cliffs", pct = 37, currency = "Breeze" },
	{ at = v(0, 80, 500), name = "Storm Peak" },
	{ at = v(-600, 120, 0), name = "Jelly Canopy" },
	{ at = v(0, 160, -800), name = "Spaghetti Reef" },
}

-- The shipped hand map: each zone's spawn (with the server's stamped box) and its bounds.
local function handMap()
	local shipped = roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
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
	return ats, boxes
end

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

	t.test("the intro: hub, the next island with its goal, one tease, then home (#1569)", function()
		local path = CutscenePath.intro(HUB, ISLANDS, HOME)
		t.expect(CutscenePath.validate(path))
		t.expect(path.id == "intro")
		t.expect(#path.keys == 1 + CutscenePath.ISLANDS + 1, "hub, next island, one tease, home")
		t.expect(path.spline and path.keys[2].t > path.keys[1].t, "one timed flight")
		t.expect(path.keys[1].caption == CutscenePath.TEXT.welcome, "the hub opens it")
		local last = path.keys[#path.keys]
		t.expect(last.eye == HOME.eye and last.look == HOME.look, "hands back where the camera is")
		t.expect(last.caption == CutscenePath.TEXT.ready, "ends on your kite")
		local cliffs = path.keys[2]
		t.expect(
			cliffs.caption == string.format(CutscenePath.TEXT.next, "Windy Cliffs", 37, "Breeze"),
			"the next island names itself and its unlock goal"
		)
		t.expect(cliffs.look == ISLANDS[1].at and cliffs.eye.x < 300, "short of it, looking at it")
		t.expect(cliffs.eye.y > ISLANDS[1].at.y, "from above")
		t.expect(path.keys[3].caption == "Storm Peak", "one further island as the tease")
		local none = CutscenePath.intro(HUB, {}, HOME)
		t.expect(CutscenePath.validate(none))
		t.expect(#none.keys == 2, "no islands left: the hub, then home")
	end)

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
		t.expect(#pts == 4, "hub + 2 of the 4 islands + home")
		t.expect(pts[1] == HUB and pts[2] == ISLANDS[1].at and pts[3] == ISLANDS[2].at)
		t.expect(pts[4].x == 9 and pts[4].y == 9, "the last leg looks back home")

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
		local ats, boxes = handMap()
		local function gap(p, box)
			local dx = math.max(box.lo.x - p.x, 0, p.x - box.hi.x)
			local dy = math.max(box.lo.y - p.y, 0, p.y - box.hi.y)
			local dz = math.max(box.lo.z - p.z, 0, p.z - box.hi.z)
			return (dx * dx + dy * dy + dz * dz) ^ 0.5
		end
		-- the stamped boxes in outside()'s shape, for the same guard the prefetch runs
		local guards = {}
		for n, box in boxes do
			local lo, hi = box.lo, box.hi
			guards[n] = {
				centre = v((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2),
				size = v(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z),
				top = hi.y,
			}
		end
		local all = {}
		for _, g in guards do
			table.insert(all, g)
		end
		local hub = v(0, 100, 300)
		local home = { eye = v(0, 120, 340), look = hub }
		-- every parked island eye: each zone's glide-in key and the intro's keys
		local eyes = {}
		for n, at in ats do
			local key = CutscenePath.zone(`z{n}`, `z{n}`, at, home).keys[3]
			table.insert(eyes, { eye = key.eye, look = key.look, own = n })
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
		for i = 2, #intro.keys - 1 do -- after the hub key, before the home leg
			table.insert(eyes, { eye = intro.keys[i].eye, look = intro.keys[i].look })
		end
		for _, key in eyes do
			-- like the client prefetch: the outside() guard runs before the path plays
			local eye = CutscenePath.outside(key.eye, key.look, all)
			for n, box in boxes do
				local g = gap(eye, box)
				t.expect(g > 0, `eye ({eye.x},{eye.y},{eye.z}) inside island {n}'s box`)
				if n == key.own then
					t.expect(
						g >= CutscenePath.LIFT - 1e-3,
						`island {n}'s own eye is {g} studs off it`
					)
				end
			end
		end
	end)

	t.test("the end hold orbits slowly; a reduced path holds its frame (#1569)", function()
		local path = {
			id = "orbit",
			keys = { { t = 0, eye = v(0, 0, 10), look = HUB } },
			hold = 1,
		}
		local start = CutscenePath.sample(path, 0)
		t.expect(start.eye.x == 0 and start.eye.z == 10, "no drift before the hold")
		local held = CutscenePath.sample(path, 0.5)
		t.expect(
			math.abs(held.eye.x + 10 * math.sin(CutscenePath.ORBIT * 0.5)) < 1e-9
				and math.abs(held.eye.z - 10 * math.cos(CutscenePath.ORBIT * 0.5)) < 1e-9,
			"the eye turns about the look point"
		)
		local still = CutscenePath.sample(CutscenePath.reduced(path), 0.5)
		t.expect(still.eye.x == 0 and still.eye.z == 10, "reduced: no orbit")
	end)

	-- The intro over the shipped map, sampled at 60 fps like the render step (#2028).
	local function flight()
		local ats = handMap()
		local hub = v(0, 100, 300)
		local islands = {}
		for n = 2, 8 do -- Config's unlock order
			table.insert(islands, { at = ats[n], name = `z{n}` })
		end
		return CutscenePath.intro(hub, islands, { eye = v(0, 120, 340), look = hub })
	end
	local DT = 1 / 60
	local function frames(path, from, to, each)
		local last = CutscenePath.sample(path, from)
		for at = from + DT, to, DT do
			local pose = CutscenePath.sample(path, at)
			each(pose, last)
			last = pose
		end
	end
	local function len(a, b)
		return ((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) ^ 0.5
	end
	local function turn(p, q) -- degrees between two poses' view directions
		local a, b = len(p.look, p.eye), len(q.look, q.eye)
		local dot = (p.look.x - p.eye.x) * (q.look.x - q.eye.x)
			+ (p.look.y - p.eye.y) * (q.look.y - q.eye.y)
			+ (p.look.z - p.eye.z) * (q.look.z - q.eye.z)
		return math.deg(math.acos(math.clamp(dot / (a * b), -1, 1)))
	end

	t.test("the intro flies one smooth path: no cut, no snap turn, 13-15 s (#2028)", function()
		local path = flight()
		for _, p in { path, CutscenePath.reduced(path) } do
			local length = CutscenePath.duration(p)
			t.expect(length >= 13 and length <= 15, `{length} s end to end`)
			local move, spin = 0, 0
			frames(p, 0, length, function(pose, last)
				for _, q in { pose.eye, pose.look } do
					t.expect(q.x == q.x and math.abs(q.x + q.y + q.z) < 1e7, "finite")
				end
				move, spin =
					math.max(move, len(pose.eye, last.eye)), math.max(spin, turn(pose, last))
			end)
			t.expect(move <= 30, `a frame moves {move} studs`)
			t.expect(spin <= 3, `a frame turns {spin} deg`)
			local home = CutscenePath.sample(p, length)
			t.expect(home.done and len(home.eye, p.keys[#p.keys].eye) < 1e-3, "lands home")
		end
	end)

	t.test("holds orbit and each flight keeps an even speed (#2028)", function()
		local path, F = flight(), CutscenePath.FLY
		local key = path.keys[2]
		frames(path, key.t + F.ramp, key.t + key.hold - F.ramp, function(pose, last)
			t.expect(len(pose.eye, last.eye) / DT >= 1, "the hold orbits")
		end)
		for i = 1, #path.keys - 1 do
			local a, b = path.keys[i], path.keys[i + 1]
			local lo, hi = math.huge, 0
			frames(path, a.t + a.hold + F.ramp, b.t - F.ramp, function(pose, last)
				local speed = len(pose.eye, last.eye) / DT
				lo, hi = math.min(lo, speed), math.max(hi, speed)
			end)
			t.expect((hi - lo) / hi < 0.15, `flight {i} speed {lo}..{hi}`)
		end
	end)

	t.test("a key re-parked mid-flight eases in, never jumps (#2028)", function()
		local path = flight()
		CutscenePath.sample(path, 1)
		local key = path.keys[2]
		key.eye = CutscenePath.park(key.look, key.eye, 60) -- the prefetch's spherecast hit
		frames(path, 1, 6, function(pose, last)
			t.expect(len(pose.eye, last.eye) <= 30, "no snap to the new park")
		end)
	end)
end
