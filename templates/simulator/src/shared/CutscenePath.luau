--!strict
-- CutscenePath (#1215): pure rules for the long camera cutscenes: the first-join fly-over of the
-- sky islands that ends on your kite, and a zone unlock that rises through the clouds and
-- glides to the new island with its name card. shared/Cutscene (#1216) keeps the short beats,
-- 6 s or less, placed from an anchor. A path is a list of keys (a time, an eye and a point to
-- look at in world studs, the easing into it and a caption) plus a hold at the end; the client
-- samples it each frame. Each cutscene plays once per player: the server saves the ids it has
-- seen. Points are plain { x, y, z } tables so Lune specs check the timing. Skip's label is
-- shared/Cutscene.TEXT.skip.
local CutscenePath = {}

CutscenePath.TEXT = table.freeze({
	welcome = "Welcome to the sky islands",
	ahead = "Islands to unlock: %s",
	next = "Next: %s - reach %d%% to 100%% %s",
	ready = "Your kite is ready. Catch the wind!",
	unlocked = "New island!",
})

-- Seconds. A leg is one glide between keys; hold is the pause on the last key. The
-- intro's holds are its shot lengths: 3 s on the hub, 4 on the next island, 2.5 on the
-- far tease and a 1.5 s settle back home, with flights between (FLY, #2028).
CutscenePath.TIMING = table.freeze({ open = 3, leg = 4, tease = 2.5, rise = 1.4, glide = 2.4 })
CutscenePath.HOLD = table.freeze({ intro = 1.5, zone = 1.6 }) -- zone: Motion.WORLD.hold's card time
CutscenePath.ISLANDS = 2 -- the intro's next island plus one further tease

CutscenePath.EASES = table.freeze({ "Linear", "Sine", "Quad", "Cut" }) -- Cut: no glide (reduced)
CutscenePath.ORBIT = math.rad(6) -- a second: a hold's slow turn about its island
CutscenePath.LIFT = 35 -- studs a framed eye holds above an island's bounding top
CutscenePath.BACK = 0.6 -- of an island's half-width the eye pulls back, plus PAD studs
CutscenePath.PAD = 80 -- and this much further out along the approach line

type P3 = { x: number, y: number, z: number }
-- A zone model's bounding box, stamped beside CutsceneAt_ (the client can't box an
-- unstreamed Atomic model): parked eyes frame it from outside, never from inside.
export type Box = { centre: P3, size: P3, top: number }
export type V3 = { x: number, y: number, z: number, box: Box? }
export type Key = {
	t: number,
	eye: V3,
	look: V3,
	ease: string?,
	caption: string?,
	title: string?,
	hold: number?,
}
export type Shot = { eye: V3, look: V3 } -- where the camera already is
-- spline: one continuous flight (#2028): each key holds `hold` s, then flies to the next
export type Path = { id: string, keys: { Key }, hold: number, reduced: boolean?, spline: boolean? }
export type Island = { at: V3, name: string, pct: number?, currency: string? }
export type Pose = { eye: V3, look: V3, caption: string?, title: string?, done: boolean }

local function v(x: number, y: number, z: number): V3
	return { x = x, y = y, z = z }
end
local function add(a: V3, b: V3): V3
	return v(a.x + b.x, a.y + b.y, a.z + b.z)
end
local function lerp(a: V3, b: V3, f: number): V3
	return v(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f, a.z + (b.z - a.z) * f)
end

-- The flat unit direction from a to b (x/z), or +z when they share a column.
local function flat(a: V3, b: V3): V3
	local dx, dz = b.x - a.x, b.z - a.z
	local len = math.sqrt(dx * dx + dz * dz)
	return if len > 1e-6 then v(dx / len, 0, dz / len) else v(0, 0, 1)
end

-- 0..1 eased (in-out for Sine and Quad); Cut holds the start until the leg ends.
function CutscenePath.ease(name: string, a: number): number
	a = math.clamp(a, 0, 1)
	if name == "Linear" then
		return a
	elseif name == "Quad" then
		return if a < 0.5 then 2 * a * a else 1 - (-2 * a + 2) ^ 2 / 2
	elseif name == "Cut" then
		return if a >= 1 then 1 else 0
	end
	return -(math.cos(math.pi * a) - 1) / 2 -- Sine
end

-- A path is usable when it starts at 0, its times climb and every ease is known.
function CutscenePath.validate(path: Path): (boolean, string?)
	local keys = path.keys
	if #keys == 0 or keys[1].t ~= 0 then
		return false, `{path.id}: the first key is at 0`
	end
	for i, key in keys do
		if i > 1 and key.t <= keys[i - 1].t then
			return false, `{path.id}: key {i} is not after key {i - 1}`
		end
		if key.ease and not table.find(CutscenePath.EASES, key.ease) then
			return false, `{path.id}: key {i} has an unknown ease {key.ease}`
		end
	end
	if path.hold < 0 then
		return false, `{path.id}: a negative hold`
	end
	return true, nil
end

function CutscenePath.duration(path: Path): number
	return path.keys[#path.keys].t + path.hold
end

-- The intro's one continuous flight (#2028): keys hold (orbiting) and fly an arc to the
-- next, on centripetal Catmull-Rom splines for the eye and the look, walked by arc length.
-- Speed is even inside a leg and blends over `ramp` s at each joint; only the first and
-- last `edge` s ease from rest. A re-parked key (the prefetch) eases in over `blend` s.
CutscenePath.FLY = table.freeze({
	total = 14.8, -- s end to end: holds scale down so the flights fit
	flight = { min = 1.8, max = 2.4, per = 1500 }, -- 1 s + chord / per studs, clamped
	edge = 0.8,
	ramp = 0.5,
	rise = 0.15, -- of its chord a flight arcs up over the gap
	steps = 200, -- arc-length samples per segment
	dolly = 4, -- studs a reduced-motion hold drifts in instead of orbiting
	settle = 10, -- studs back from home the settle starts
	blend = 0.5,
})

local function sub(a: V3, b: V3): V3
	return v(a.x - b.x, a.y - b.y, a.z - b.z)
end
local function len3(a: V3, b: V3): number
	local d = sub(a, b)
	return math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
end
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Centripetal Catmull-Rom (alpha 0.5) from p1 to p2 at f 0..1, Barry-Goldman form.
local function cr(p0: V3, p1: V3, p2: V3, p3: V3, f: number): V3
	local t1 = math.max(len3(p0, p1) ^ 0.5, 1e-4)
	local t2 = t1 + math.max(len3(p1, p2) ^ 0.5, 1e-4)
	local t3 = t2 + math.max(len3(p2, p3) ^ 0.5, 1e-4)
	local t = t1 + (t2 - t1) * f
	local a1, a2, a3 =
		lerp(p0, p1, t / t1), lerp(p1, p2, (t - t1) / (t2 - t1)), lerp(p2, p3, (t - t2) / (t3 - t2))
	return lerp(lerp(a1, a2, t / t2), lerp(a2, a3, (t - t1) / (t3 - t1)), (t - t1) / (t2 - t1))
end

type Track = { q: { V3 }, cum: { { number } } } -- q: the points, ends doubled
type Leg = {
	t0: number,
	d: number,
	first: number,
	last: number,
	key: Key,
	le: number,
	lq: number,
	u0: number,
	u1: number,
	rs: number,
	re: number,
	c: number,
}
type Curve = {
	eye: Track,
	look: Track,
	legs: { Leg },
	eyes: { V3 },
	blend: { t: number, eye: V3, look: V3 }?,
}

local function track(points: { V3 }): Track
	local q = table.clone(points)
	table.insert(q, 1, points[1])
	table.insert(q, points[#points])
	local cum = {}
	for j = 1, #points - 1 do
		local c, last = { 0 }, q[j + 1]
		for k = 1, CutscenePath.FLY.steps do
			local p = cr(q[j], q[j + 1], q[j + 2], q[j + 3], k / CutscenePath.FLY.steps)
			c[k + 1] = c[k] + len3(last, p)
			last = p
		end
		cum[j] = c
	end
	return { q = q, cum = cum }
end

local function span(tr: Track, g: Leg): number
	local n = 0
	for j = g.first, g.last do
		n += tr.cum[j][#tr.cum[j]]
	end
	return n
end

-- The point `s` studs along a leg of a track (binary search of each segment's table).
local function along(tr: Track, g: Leg, s: number): V3
	local j = g.first
	while j < g.last and s > tr.cum[j][#tr.cum[j]] do
		s -= tr.cum[j][#tr.cum[j]]
		j += 1
	end
	local c, lo, hi = tr.cum[j], 1, #tr.cum[j]
	s = math.clamp(s, 0, c[hi])
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if c[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local f = (lo - 1 + (if c[hi] > c[lo] then (s - c[lo]) / (c[hi] - c[lo]) else 0)) / (#c - 1)
	local q = tr.q
	return cr(q[j], q[j + 1], q[j + 2], q[j + 3], f)
end

-- Studs flown `tau` s into a leg: smoothstep speed ramps u0 -> c and c -> u1, cruise between.
local function travelled(g: Leg, tau: number): number
	local function ramp(x: number): number -- the integral of smoothstep, 0..1/2
		return x ^ 3 - x ^ 4 / 2
	end
	tau = math.clamp(tau, 0, g.d)
	local cruise = g.d - g.rs - g.re
	if tau < g.rs then
		local x = tau / g.rs
		return g.rs * (g.u0 * x + (g.c - g.u0) * ramp(x))
	end
	local s = g.rs * (g.u0 + g.c) / 2 + g.c * math.min(tau - g.rs, cruise)
	if tau <= g.rs + cruise then
		return s
	end
	local y = (tau - g.rs - cruise) / g.re
	return s + g.re * (g.c * y + (g.u1 - g.c) * ramp(y))
end

local function build(path: Path): Curve
	local F, keys = CutscenePath.FLY, path.keys
	local eyes, looks, legs, held = {}, {}, {}, {}
	local function leg(t0: number, d: number, key: Key)
		local first = if #legs > 0 then legs[#legs].last + 1 else 1
		table.insert(legs, { t0 = t0, d = d, first = first, last = #eyes - 1, key = key } :: any)
	end
	for i, key in keys do
		local e, l = key.eye, key.look
		local shot = {}
		if i == #keys then -- the settle: a short glide in to the camera's own view
			local back, len = sub(e, l), math.max(len3(e, l), 1e-6)
			local out = F.settle / len
			shot = { add(e, v(back.x * out, back.y * out + F.settle / 2, back.z * out)), e }
		else
			local h = key.hold or 0
			for k = -1, 1 do
				if path.reduced then -- a slow dolly in along the view line
					shot[k + 2] = lerp(e, l, -k * F.dolly / 2 / math.max(len3(e, l), 1e-6))
				else -- the orbit about the island's look point
					local a = CutscenePath.ORBIT * h / 2 * k
					local dx, dz = e.x - l.x, e.z - l.z
					shot[k + 2] = v(
						l.x + dx * math.cos(a) - dz * math.sin(a),
						e.y,
						l.z + dx * math.sin(a) + dz * math.cos(a)
					)
				end
			end
		end
		if i > 1 then -- the flight: an arc rising over the gap
			local a, b, prev = eyes[#eyes], shot[1], keys[i - 1]
			table.insert(eyes, add(lerp(a, b, 0.5), v(0, F.rise * len3(a, b), 0)))
			table.insert(looks, lerp(prev.look, l, 0.5))
			table.insert(eyes, b)
			table.insert(looks, l)
			local t0 = prev.t + (prev.hold or 0)
			leg(t0, key.t - t0, key)
		else
			table.insert(eyes, shot[1])
			table.insert(looks, l)
		end
		for k = 2, #shot do
			table.insert(eyes, shot[k])
			table.insert(looks, l)
		end
		leg(key.t, if i == #keys then path.hold else key.hold or 0, key)
		held[i] = e
	end
	local curve = { eye = track(eyes), look = track(looks), legs = legs, eyes = held }
	for _, g in legs do
		g.le, g.lq = span(curve.eye, g), span(curve.look, g)
	end
	for i, g in legs do -- joints run at the slower leg's mean speed
		local prev, nxt = legs[i - 1], legs[i + 1]
		local mean = g.le / math.max(g.d, 1e-6)
		g.u0 = if prev then math.min(mean, prev.le / math.max(prev.d, 1e-6)) else 0
		g.u1 = if nxt then math.min(mean, nxt.le / math.max(nxt.d, 1e-6)) else 0
		g.rs, g.re = if prev then F.ramp else F.edge, if nxt then F.ramp else F.edge
		local fit = math.min(1, g.d / (g.rs + g.re))
		g.rs, g.re = g.rs * fit, g.re * fit
		g.c = (g.le - g.rs * g.u0 / 2 - g.re * g.u1 / 2) / math.max(g.d - g.rs / 2 - g.re / 2, 1e-6)
	end
	return curve
end

local function fly(curve: Curve, t: number): (V3, V3, Key)
	local legs = curve.legs
	local g = legs[1]
	for _, leg in legs do
		if t >= leg.t0 then
			g = leg
		end
	end
	local s = travelled(g, t - g.t0)
	local f = if g.le > 1e-6 then s / g.le else math.clamp((t - g.t0) / math.max(g.d, 1e-6), 0, 1)
	local eye, look = along(curve.eye, g, s), along(curve.look, g, f * g.lq)
	local b = curve.blend
	if b and t >= b.t then
		local w = 1 - smooth((t - b.t) / CutscenePath.FLY.blend)
		eye, look =
			add(eye, v(b.eye.x * w, b.eye.y * w, b.eye.z * w)),
			add(look, v(b.look.x * w, b.look.y * w, b.look.z * w))
	end
	return eye, look, g.key
end

-- Each spline path's curve, rebuilt when a key's eye is re-parked (eased from the old one).
local curves: { [Path]: Curve } = setmetatable({}, { __mode = "k" }) :: any
local function curveAt(path: Path, t: number): Curve
	local old = curves[path]
	if old then
		local stale = false
		for i, key in path.keys do
			stale = stale or old.eyes[i] ~= key.eye
		end
		if not stale then
			return old
		end
	end
	local new = build(path)
	if old then
		local e0, l0 = fly(old, t)
		local e1, l1 = fly(new, t)
		new.blend = { t = t, eye = sub(e0, e1), look = sub(l0, l1) }
	end
	curves[path] = new
	return new
end

-- The camera at `t` seconds in. A key's caption shows on the way to it and while it holds.
function CutscenePath.sample(path: Path, t: number): Pose
	if path.spline then
		local eye, look, key = fly(curveAt(path, t), t)
		local done = t >= CutscenePath.duration(path)
		return { eye = eye, look = look, caption = key.caption, title = key.title, done = done }
	end
	local keys = path.keys
	local i = 1
	while i < #keys and keys[i + 1].t <= t do
		i += 1
	end
	local from, to = keys[i], keys[math.min(i + 1, #keys)]
	local f = if to == from
		then 1
		else CutscenePath.ease(to.ease or "Sine", (t - from.t) / (to.t - from.t))
	local pose = {
		eye = lerp(from.eye, to.eye, f),
		look = lerp(from.look, to.look, f),
		caption = to.caption,
		title = to.title,
		done = t >= CutscenePath.duration(path),
	}
	-- The end hold's slow orbit (#1569): the eye turns about the look point so the last
	-- shot moves instead of sitting still; a reduced path holds the frame.
	local held = t - keys[#keys].t
	if held > 0 and not path.reduced then
		local a = CutscenePath.ORBIT * held
		local dx, dz = pose.eye.x - pose.look.x, pose.eye.z - pose.look.z
		pose.eye = v(
			pose.look.x + dx * math.cos(a) - dz * math.sin(a),
			pose.eye.y,
			pose.look.z + dx * math.sin(a) + dz * math.cos(a)
		)
	end
	return pose
end

-- Reduced motion: the same beats and captions, each a hard cut instead of a glide (a
-- spline path keeps its flight and only drops the orbit).
function CutscenePath.reduced(path: Path): Path
	if path.spline then -- the flight still glides; its holds dolly instead of orbiting
		return { id = path.id, keys = path.keys, hold = path.hold, reduced = true, spline = true }
	end
	local keys = {}
	for i, key in path.keys do
		keys[i] = table.clone(key)
		keys[i].ease = "Cut"
	end
	return { id = path.id, keys = keys, hold = path.hold, reduced = true }
end

-- The id a zone's unlock cutscene saves under; the intro is "intro".
function CutscenePath.zoneId(zoneId: string): string
	return `zone_{zoneId}`
end

-- Every id the server accepts: the intro and each zone past the free first one.
function CutscenePath.ids(config: any): { string }
	local ids = { "intro" }
	for i, zone in config.zones do
		if i > 1 then
			table.insert(ids, CutscenePath.zoneId(zone.id))
		end
	end
	return ids
end

-- Frame an island from outside its bounding box (#1569): the eye backs down the approach
-- line by 60% of the half-width plus PAD studs, LIFT studs over the top; the look is the
-- centre plus a fifth of the island's height -- a 3/4 aerial filling about 60% of the
-- frame, never from inside. With no stamped box it parks off the pad the old way.
local function frame(at: V3, dir: V3): (V3, V3)
	local box = at.box
	if not box then
		return add(at, v(-dir.x * 90 - dir.z * 70, 55, -dir.z * 90 + dir.x * 70)), at
	end
	local b = box :: Box -- non-nil past the guard above (like park's `gap`)
	local c = b.centre
	local out = math.max(b.size.x, b.size.z) / 2 * CutscenePath.BACK + CutscenePath.PAD
	local eye = v(c.x - dir.x * out, b.top + CutscenePath.LIFT, c.z - dir.z * out)
	local look = v(c.x, c.y + 0.2 * b.size.y, c.z)
	return eye, look
end

-- The first-join fly-over: a hold high over the hub, then the NEXT island to unlock
-- (`islands[1]`, in Config's unlock order, with its Breeze goal on the caption), a tease of
-- one further island, then a settle on `home`, the camera's own view. Holds are the shot
-- lengths (3, 4, 2.5 and 1.5 s), scaled down so they and the flights fit FLY.total (#2028).
function CutscenePath.intro(hub: V3, islands: { Island }, home: Shot): Path
	local T, F = CutscenePath.TIMING, CutscenePath.FLY
	local keys: { Key } = {
		{
			t = 0,
			eye = add(hub, v(0, 160, 200)),
			look = hub,
			caption = CutscenePath.TEXT.welcome,
			hold = T.open,
		},
	}
	for i = 1, math.min(#islands, CutscenePath.ISLANDS) do
		local island = islands[i]
		local eye, look = frame(island.at, flat(hub, island.at))
		local caption = island.name
		if i == 1 and island.pct then
			caption = string.format(
				CutscenePath.TEXT.next,
				island.name,
				island.pct :: number,
				island.currency or ""
			)
		end
		local hold = if i == 1 then T.leg else T.tease
		table.insert(keys, { t = 0, eye = eye, look = look, caption = caption, hold = hold })
	end
	table.insert(
		keys,
		{ t = 0, eye = home.eye, look = home.look, caption = CutscenePath.TEXT.ready }
	)
	local holds, flying, flights = CutscenePath.HOLD.intro, 0, {}
	for i = 1, #keys - 1 do
		local chord = len3(keys[i].eye, keys[i + 1].eye)
		flights[i] = math.clamp(1 + chord / F.flight.per, F.flight.min, F.flight.max)
		holds, flying = holds + (keys[i].hold or 0), flying + flights[i]
	end
	local k = math.clamp((F.total - flying) / holds, 0.5, 1)
	for i = 2, #keys do
		local prev = keys[i - 1]
		prev.hold = (prev.hold or 0) * k
		keys[i].t = prev.t + (prev.hold or 0) + flights[i - 1]
	end
	return { id = "intro", keys = keys, hold = CutscenePath.HOLD.intro * k, spline = true }
end

-- A zone unlock: up through the clouds from `home`, a glide to the island and its name card.
function CutscenePath.zone(zoneId: string, name: string, island: V3, home: Shot): Path
	local T = CutscenePath.TIMING
	local toward = flat(home.eye, island)
	local up = add(home.eye, v(0, 60, 0))
	local near, look = frame(island, toward)
	return {
		id = CutscenePath.zoneId(zoneId),
		keys = {
			{ t = 0, eye = home.eye, look = home.look },
			{ t = T.rise, eye = up, look = look, ease = "Quad" },
			{
				t = T.rise + T.glide,
				eye = near,
				look = look,
				caption = name,
				title = CutscenePath.TEXT.unlocked,
			},
		},
		hold = CutscenePath.HOLD.zone,
	}
end

-- The points a path's camera looks at, in leg order, each once (#1569): the cutscene's
-- stream requests. Islands sit outside the streaming radius, so each leg's look point is
-- asked for while the leg before it plays.
function CutscenePath.lookPoints(path: Path): { V3 }
	local out, seen = {}, {}
	for _, key in path.keys do
		local look = key.look
		local k = `{look.x},{look.y},{look.z}`
		if not seen[k] then
			seen[k] = true
			table.insert(out, look)
		end
	end
	return out
end

CutscenePath.PARK_PAD = 10 -- studs the camera stops short of a blocker (its sweep is 6)
CutscenePath.PARK_MIN = 8 -- and it never parks closer than this to its look point

-- Where an eye parks so the line from `look` is clear (#1569): `clear` is the cast
-- distance from look to the first blocker (nil = nothing in the way). An eye parked
-- inside a tree crown reads as the canopy filling the frame, so it pulls to just short
-- of the hit — never nearer than PARK_MIN studs out.
function CutscenePath.park(look: V3, eye: V3, clear: number?): V3
	if not clear then
		return eye
	end
	local d = v(eye.x - look.x, eye.y - look.y, eye.z - look.z)
	local dist = math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
	if dist < 1e-6 then
		return eye
	end
	local gap = clear :: number -- non-nil past the guard above
	local t = math.clamp(gap - CutscenePath.PARK_PAD, CutscenePath.PARK_MIN, dist) / dist
	return lerp(look, eye, t)
end

-- Runtime guard (#1569): if a parked eye still lands inside a stamped zone's box — a
-- re-park from a spherecast hit can pull it back in — push it out along its look->eye
-- line to the far face, plus PARK_PAD studs.
function CutscenePath.outside(eye: V3, look: V3, boxes: { Box }): V3
	local d = v(eye.x - look.x, eye.y - look.y, eye.z - look.z)
	local len = math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
	if len < 1e-6 then
		return eye
	end
	d = v(d.x / len, d.y / len, d.z / len)
	local push = 0
	for _, box in boxes do
		local c, s = box.centre, box.size
		if
			math.abs(eye.x - c.x) <= s.x / 2
			and math.abs(eye.y - c.y) <= s.y / 2
			and math.abs(eye.z - c.z) <= s.z / 2
		then
			local t = 1e9 -- the eye leaves the box on the first axis the line crosses
			for _, k in { "x", "y", "z" } do
				local dd = (d :: any)[k]
				if math.abs(dd) > 1e-9 then
					local face = if dd > 0 then c[k] + s[k] / 2 else c[k] - s[k] / 2
					t = math.min(t, (face - (eye :: any)[k]) / dd)
				end
			end
			if t < 1e9 then
				push = math.max(push, t + CutscenePath.PARK_PAD)
			end
		end
	end
	return if push > 0 then add(eye, v(d.x * push, d.y * push, d.z * push)) else eye
end

-- The letterbox at `t`, 0..1 (#1216's Cutscene.BARS timing): easing in over the start and out
-- over the end, snapped to 1 under reduced motion. `edge` is the ease time and `ease` its curve.
function CutscenePath.letterbox(
	path: Path,
	t: number,
	edge: number,
	ease: (number) -> number,
	reduced: boolean?
): number
	local length = CutscenePath.duration(path)
	if t < 0 or t >= length then
		return 0
	end
	return if reduced then 1 else ease(math.min(t / edge, (length - t) / edge, 1))
end

-- The bottom bar's text for a pose: its name-card title over its caption, or nil.
function CutscenePath.text(pose: Pose): string?
	return if pose.title and pose.caption then `{pose.title}\n{pose.caption}` else pose.caption
end

return table.freeze(CutscenePath)
