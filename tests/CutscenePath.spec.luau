-- CutscenePath (#1215): the flight spline (one continuous arc-length sweep), the
-- composite hold arcs, captions, the reduced cut, the saved ids, and the intro and
-- zone unlock paths.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local CutscenePath = require("../templates/simulator/src/shared/CutscenePath")

local function v(x, y, z)
	return { x = x, y = y, z = z }
end
local HUB = v(0, 0, 0)
-- legs are ~1000 studs so the flight keeps a constant-speed stretch past the ramp
-- windows (RAMP_T at SPEED covers ~170 studs a side); every key holds, so each gets
-- a hold loop's worth of controls plus approach/exit pads.
local PATH = CutscenePath.path("test", {
	{ eye = v(0, 100, 0), look = HUB },
	{ eye = v(0, 50, 1000), look = v(0, 0, 1000), caption = "Hello" },
	{ eye = v(30, 20, 2000), look = v(30, 0, 2000), caption = "Ready", title = "New" },
}, { 0.5, 0.5, 1 })
local HOME = { eye = v(0, 10, 20), look = HUB }
local ISLANDS = {
	{ at = v(300, 40, 0), name = "Windy Cliffs", pct = 37, currency = "Breeze" },
	{ at = v(0, 80, 500), name = "Storm Peak" },
	{ at = v(-600, 120, 0), name = "Crystal Canopy" },
	{ at = v(0, 160, -800), name = "Spaghetti Reef" },
}

local function d(a, b)
	return ((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) ^ 0.5
end
local function unit(a)
	local n = d(a, v(0, 0, 0))
	return v(a.x / n, a.y / n, a.z / n)
end
local function deg(a, b) -- the angle between two vectors, in degrees
	local dot = (a.x * b.x + a.y * b.y + a.z * b.z) / (d(a, v(0, 0, 0)) * d(b, v(0, 0, 0)))
	return math.deg(math.acos(math.clamp(dot, -1, 1)))
end
-- the first/last span index a key owns (of a kind: "leg" lands on it, "dwell" is its hold)
local function spanRange(mot, i, wantKind)
	local first, last
	for j = 1, #mot.ctrlT - 1 do
		if mot.cap[j] == i and (not wantKind or mot.kind[j] == wantKind) then
			first = first or j
			last = j
		end
	end
	return first, last
end
-- the time at an arc position (bisect the length table, then inverse the envelope)
local function timeAtArc(path, s)
	local sp, mot = path.spline.eye, path.motion :: any
	local lo, hi = 1, #sp.cum
	while lo < hi - 1 do
		local mid = (lo + hi) // 2
		if sp.cum[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	return mot.t[lo] + (s - sp.cum[lo]) / math.max(mot.v[lo], 1e-6)
end

return function(t)
	t.test("a path's splines pass through every key and length is arced out", function()
		local sp = PATH.spline.eye
		local mot = PATH.motion :: any
		for i, key in PATH.keys do
			local pt = CutscenePath.sample(PATH, mot.ctrlT[mot.keyMark[i]])
			t.expect(d(pt.eye, key.eye) < 1e-3, `key {i} sits on the eye spline mid-hold`)
		end
		t.expect(sp.len == sp.cum[#sp.cum], "the length table ends at the spline length")
	end)

	t.test("sampling sweeps one timeline; captions lead to their key; it ends done", function()
		t.expect(CutscenePath.validate(PATH))
		local mot = PATH.motion :: any
		local start = CutscenePath.sample(PATH, 0)
		t.expect(not start.done and start.caption == nil, "opens quietly near the hub")
		-- mid-leg-1 (the leg span arriving at key 2) shows key 2's caption on the way
		local leg = spanRange(mot, 2, "leg")
		local midLeg = CutscenePath.sample(PATH, (mot.ctrlT[leg] + mot.ctrlT[leg + 1]) / 2)
		t.expect(
			midLeg.caption == "Hello" and midLeg.eye.z > 100 and midLeg.eye.z < 1000,
			"mid-flight toward the caption's key"
		)
		-- key 2's hold loop passes through the key itself at its mark's time
		local onKey = CutscenePath.sample(PATH, mot.ctrlT[mot.keyMark[2]])
		t.expect(math.abs(onKey.eye.z - 1000) < 1e-3, "the hold's arc runs through the key")
		local over = CutscenePath.sample(PATH, PATH.total)
		t.expect(over.done and over.eye.x == 30, "done after the hold, on the last key")
	end)

	t.test(
		"the flight holds a constant SPEED mid-leg, eases only at the very ends (#1569)",
		function()
			local mot = PATH.motion :: any
			local sp = PATH.spline.eye
			local leg = spanRange(mot, 2, "leg")
			-- mid-ARC (mid-time lands inside the slow ramp windows on purpose)
			local mid = timeAtArc(PATH, (sp.ctrl[leg] + sp.ctrl[leg + 1]) / 2)
			local a = CutscenePath.sample(PATH, mid)
			local b = CutscenePath.sample(PATH, mid + 0.05)
			local step = d(a.eye, b.eye)
			t.expect(
				math.abs(step - CutscenePath.SPEED * 0.05) < CutscenePath.SPEED * 0.006,
				`mid-leg speed {step / 0.05} studs/s, not {CutscenePath.SPEED}`
			)
			-- the first seconds accelerate in; the last decelerate out
			local p0, p1 = CutscenePath.sample(PATH, 0), CutscenePath.sample(PATH, 0.05)
			t.expect(
				d(p0.eye, p1.eye) < CutscenePath.SPEED * 0.02,
				"the launch ramps up, not a snap to cruise"
			)
		end
	)

	t.test("no frame ever stalls: holds keep an orbit going (#1569)", function()
		local mot = PATH.motion :: any
		local k2 = PATH.keys[2]
		-- somewhere in key 2's hold the eye swings well away from the key itself
		local first, last = spanRange(mot, 2, "dwell")
		local farthest = 0
		for q = 0, 8 do
			local pt = CutscenePath.sample(
				PATH,
				mot.ctrlT[first] + (mot.ctrlT[last + 1] - mot.ctrlT[first]) * q / 8
			)
			farthest = math.max(farthest, d(pt.eye, k2.eye))
		end
		t.expect(farthest > 3, "mid-hold the eye is away on the arc, not parked")
		local still = 0 -- every 1/30 s step must move something
		for tt = 0, PATH.total, 1 / 30 do
			local a = CutscenePath.sample(PATH, tt)
			local b = CutscenePath.sample(PATH, tt + 1 / 30)
			if d(a.eye, b.eye) < 0.02 then
				still += 1
			end
		end
		t.expect(still <= 2, `{still} frozen frames in the whole path`)
	end)

	t.test(
		"the flight never snaps: view turn under 90 deg/s, eye steps turn under 3 deg (#1569)",
		function()
			local function sweep(path, dt)
				local worstView, worstTurn, worstJerk = 0, 0, 0
				local lastStep = nil
				local tt = 0
				while tt < path.total - dt do
					local p = CutscenePath.sample(path, tt)
					local q = CutscenePath.sample(path, tt + dt)
					local pd = unit(v(p.look.x - p.eye.x, p.look.y - p.eye.y, p.look.z - p.eye.z))
					local qd = unit(v(q.look.x - q.eye.x, q.look.y - q.eye.y, q.look.z - q.eye.z))
					worstView = math.max(worstView, deg(pd, qd) / dt)
					local step = v(q.eye.x - p.eye.x, q.eye.y - p.eye.y, q.eye.z - p.eye.z)
					local len = d(step, v(0, 0, 0))
					if lastStep and len >= 2 and d(lastStep, v(0, 0, 0)) >= 2 then
						worstTurn = math.max(worstTurn, deg(step, lastStep))
						worstJerk =
							math.max(worstJerk, math.abs(len - d(lastStep, v(0, 0, 0))) / dt)
					end
					lastStep = step
					tt += dt
				end
				return worstView, worstTurn, worstJerk
			end
			local path = CutscenePath.intro(HUB, ISLANDS, HOME)
			local view, turn, jerk = sweep(path, 1 / 30)
			t.expect(view <= 90, `{view} deg/s of view turn (the camera never whips)`)
			t.expect(turn <= 3, `{turn} deg of step turn in a 30 Hz frame (one smooth spline)`)
			t.expect(jerk <= 2200, `{jerk} studs/s^2 of speed change (jerk is bounded)`)
			local zone = CutscenePath.zone("cliffs", "Windy Cliffs", v(400, 60, 0), HOME)
			local zv, zt = sweep(zone, 1 / 60)
			t.expect(zv <= 90 and zt <= 3, "the unlock glide too")
		end
	)

	t.test("reduced motion keeps beats and captions but cuts", function()
		local path = CutscenePath.reduced(PATH)
		t.expect(CutscenePath.validate(path))
		t.expect(CutscenePath.duration(path) == CutscenePath.duration(PATH), "the same length")
		local mot = PATH.motion :: any
		local leg = spanRange(mot, 2, "leg")
		local cut = CutscenePath.sample(path, (mot.ctrlT[leg] + mot.ctrlT[leg + 1]) / 2)
		t.expect(cut.eye.y == 50 and cut.caption == "Hello", "mid-leg already on the leg's key")
		t.expect(PATH.keys[3].eye.x == 30, "the original path is untouched")
	end)

	t.test("validate rejects bad paths; ids list the intro and every paid zone", function()
		t.expect(not CutscenePath.validate({ id = "x", keys = {}, dwells = {} }))
		local short = CutscenePath.path("x", { { eye = HUB, look = HUB } }, {})
		t.expect(not CutscenePath.validate(short), "a dwell per key")
		local long = CutscenePath.path("x", { { eye = HUB, look = HUB } }, { 1, 2 })
		t.expect(not CutscenePath.validate(long), "no spare dwells")
		local ids = CutscenePath.ids({ zones = { { id = "meadow" }, { id = "cliffs" } } })
		t.expect(#ids == 2 and ids[1] == "intro" and ids[2] == "zone_cliffs")
	end)

	t.test("the intro: hub, the next island with its goal, one tease, then home (#1569)", function()
		local path = CutscenePath.intro(HUB, ISLANDS, HOME)
		t.expect(CutscenePath.validate(path))
		t.expect(path.id == "intro")
		t.expect(#path.keys == 1 + CutscenePath.ISLANDS + 1, "hub, next island, one tease, home")
		local mot = path.motion :: any
		-- the holds roughly keep their beat times (span kinds mark each key's dwell)
		local beats = { CutscenePath.TIMING.open, CutscenePath.TIMING.leg }
		for i, want in beats do
			local first, last = spanRange(mot, i, "dwell")
			local got = mot.ctrlT[last + 1] - mot.ctrlT[first]
			t.expect(math.abs(got - want) < want * 0.35, `key {i}'s hold runs {got} s, not ~{want}`)
		end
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
		local card = CutscenePath.sample(path, CutscenePath.duration(path) - 0.01)
		t.expect(card.caption == "Windy Cliffs" and card.title == CutscenePath.TEXT.unlocked)
		local gaze =
			unit(v(card.look.x - card.eye.x, card.look.y - card.eye.y, card.look.z - card.eye.z))
		local at = unit(v(island.x - card.eye.x, island.y - card.eye.y, island.z - card.eye.z))
		t.expect(card.eye.x < island.x and deg(gaze, at) < 2, "parked short of it, looking at it")
		t.expect(CutscenePath.sample(path, CutscenePath.duration(path)).done)
	end)

	t.test("the letterbox eases in and out over the path and snaps when reduced", function()
		local function ease(f)
			return f
		end
		local length = CutscenePath.duration(PATH)
		t.expect(CutscenePath.letterbox(PATH, 0, 0.5, ease) == 0, "closed at the start")
		t.expect(CutscenePath.letterbox(PATH, 0.25, 0.5, ease) == 0.5, "half in")
		t.expect(
			CutscenePath.letterbox(PATH, length / 2, 0.5, ease) == 1,
			"shut through the middle"
		)
		t.expect(CutscenePath.letterbox(PATH, length - 0.25, 0.5, ease) == 0.5, "half out")
		t.expect(CutscenePath.letterbox(PATH, length, 0.5, ease) == 0, "gone once done")
		t.expect(CutscenePath.letterbox(PATH, 0, 0.5, ease, true) == 1, "reduced: snapped")
		local card = CutscenePath.sample(PATH, PATH.total - 0.05)
		t.expect(CutscenePath.text(card) == "New\nReady", "a name card stacks its title")
		local mot = PATH.motion :: any
		local leg = spanRange(mot, 2, "leg")
		t.expect(
			CutscenePath.text(CutscenePath.sample(PATH, (mot.ctrlT[leg] + mot.ctrlT[leg + 1]) / 2))
				== "Hello"
		)
	end)

	t.test("lookPoints lists each leg's look point once, in leg order (#1569)", function()
		local points = CutscenePath.lookPoints(PATH)
		t.expect(#points == 3, "the three keys' looks")
		t.expect(points[1] == HUB and points[2].z == 1000, "in key order")

		local path = CutscenePath.intro(HUB, ISLANDS, { eye = v(0, 10, 20), look = v(9, 9, 9) })
		local pts = CutscenePath.lookPoints(path)
		t.expect(#pts == 4, "hub + 2 of the 4 islands + home")
		t.expect(pts[1] == HUB and pts[2] == ISLANDS[1].at and pts[3] == ISLANDS[2].at)
		t.expect(pts[4].x == 9 and pts[4].y == 9, "the last leg looks back home")

		local unlock = CutscenePath.zone("cliffs", "Windy Cliffs", ISLANDS[1].at, HOME)
		local zp = CutscenePath.lookPoints(unlock)
		t.expect(
			#zp == 2 and zp[2].x == ISLANDS[1].at.x,
			"the island once, though two keys look at it"
		)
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
		local dd = (off.x ^ 2 + off.z ^ 2) ^ 0.5
		t.expect(math.abs(dd - (50 - CutscenePath.PARK_PAD)) < 1e-6, "angled ray too")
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

	t.test("the hold arc swings the eye and passes through the key (#1569)", function()
		local path = CutscenePath.path("orbit", { { eye = v(0, 0, 10), look = HUB } }, { 1 })
		local mot = path.motion :: any
		local start = CutscenePath.sample(path, 0)
		t.expect(d(start.eye, path.keys[1].eye) > 1, "the hold enters on the arc's near shoulder")
		local mid = CutscenePath.sample(path, mot.ctrlT[mot.keyMark[1]])
		t.expect(d(mid.eye, path.keys[1].eye) < 1e-3, "and swings through the key at mid-hold")
		local still = CutscenePath.sample(CutscenePath.reduced(path), mot.ctrlT[1] + 0.4)
		t.expect(still.eye.x == 0 and still.eye.z == 10, "reduced: the hold keeps the key's frame")
	end)

	t.test("parked key eyes stay out of each island's bounding box (hand map)", function()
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
		-- the stamped boxes in outside()'s shape, for the same guard the prefetch runs
		local all = {}
		for _, box in boxes do
			local lo, hi = box.lo, box.hi
			table.insert(all, {
				centre = v((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2),
				size = v(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z),
				top = hi.y,
			})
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
end
