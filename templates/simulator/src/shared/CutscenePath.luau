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
	ready = "Your kite is ready. Catch the wind!",
	unlocked = "New island!",
})

-- Seconds. A leg is one glide between keys; hold is the pause on the last key.
CutscenePath.TIMING = table.freeze({ open = 2.4, leg = 2.6, home = 2.2, rise = 1.4, glide = 2.4 })
CutscenePath.HOLD = table.freeze({ intro = 1.2, zone = 1.6 }) -- zone: Motion.WORLD.hold's card time
CutscenePath.ISLANDS = 3 -- the intro flies past at most this many islands

CutscenePath.EASES = table.freeze({ "Linear", "Sine", "Quad", "Cut" }) -- Cut: no glide (reduced)
CutscenePath.CLEAR = 40 -- studs a parked eye keeps above an island's bounding top

type P3 = { x: number, y: number, z: number }
-- A zone model's bounding box, stamped beside CutsceneAt_ (the client can't box an
-- unstreamed Atomic model): parked eyes frame it from outside, never from inside.
export type Box = { centre: P3, size: P3, top: number }
export type V3 = { x: number, y: number, z: number, box: Box? }
export type Key = { t: number, eye: V3, look: V3, ease: string?, caption: string?, title: string? }
export type Shot = { eye: V3, look: V3 } -- where the camera already is
export type Path = { id: string, keys: { Key }, hold: number }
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

-- The camera at `t` seconds in. A key's caption shows on the way to it and while it holds.
function CutscenePath.sample(path: Path, t: number): Pose
	local keys = path.keys
	local i = 1
	while i < #keys and keys[i + 1].t <= t do
		i += 1
	end
	local from, to = keys[i], keys[math.min(i + 1, #keys)]
	local f = if to == from
		then 1
		else CutscenePath.ease(to.ease or "Sine", (t - from.t) / (to.t - from.t))
	return {
		eye = lerp(from.eye, to.eye, f),
		look = lerp(from.look, to.look, f),
		caption = to.caption,
		title = to.title,
		done = t >= CutscenePath.duration(path),
	}
end

-- Reduced motion: the same beats and captions, each a hard cut instead of a glide.
function CutscenePath.reduced(path: Path): Path
	local keys = {}
	for i, key in path.keys do
		keys[i] = table.clone(key)
		keys[i].ease = "Cut"
	end
	return { id = path.id, keys = keys, hold = path.hold }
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
-- line by half the widest span plus 120 studs, 60 over the top; the look is the centre
-- at 70% of the island's height — a 3/4 aerial of the whole island, never from inside.
-- With no stamped box it parks off the pad the old way.
local function frame(at: V3, dir: V3): (V3, V3)
	local box = at.box
	if not box then
		return add(at, v(-dir.x * 90 - dir.z * 70, 55, -dir.z * 90 + dir.x * 70)), at
	end
	local c = box.centre
	local out = math.max(box.size.x, box.size.z) / 2 + 120
	local eye = v(c.x - dir.x * out, box.top + 60, c.z - dir.z * out)
	local look = v(c.x, box.top - 0.3 * box.size.y, c.z) -- 70% of the island's height
	return eye, look
end

-- The first-join fly-over: high over the hub, past up to ISLANDS islands still to unlock
-- (`islands`, nearest first, each { at, name }), then down to `home`, the camera's own view.
function CutscenePath.intro(hub: V3, islands: { { at: V3, name: string } }, home: Shot): Path
	local T = CutscenePath.TIMING
	local keys: { Key } = { { t = 0, eye = add(hub, v(0, 160, 200)), look = hub } }
	local t = T.open
	table.insert(keys, {
		t = t,
		eye = add(hub, v(-120, 110, 120)),
		look = hub,
		caption = CutscenePath.TEXT.welcome,
	})
	for i = 1, math.min(#islands, CutscenePath.ISLANDS) do
		local at = islands[i].at
		local d = flat(hub, at) -- framed from outside its box, looking back at it
		t += T.leg
		local eye, look = frame(at, d)
		local caption = string.format(CutscenePath.TEXT.ahead, islands[i].name)
		table.insert(keys, { t = t, eye = eye, look = look, caption = caption })
	end
	t += if #islands > 0 then T.leg else T.home
	table.insert(
		keys,
		{ t = t, eye = home.eye, look = home.look, caption = CutscenePath.TEXT.ready }
	)
	return { id = "intro", keys = keys, hold = CutscenePath.HOLD.intro }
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
