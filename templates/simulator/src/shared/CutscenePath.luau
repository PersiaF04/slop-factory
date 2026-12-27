--!strict
-- CutscenePath (#1215): pure rules for the long camera cutscenes, the first-join intro and zone
-- unlocks. shared/Cutscene (#1216) keeps the short beats, 6 s or less, placed from an anchor. A
-- path is a list of keys (a time, an eye and a point to look at in world studs, the easing into
-- it and a caption) plus a hold at the end; the client samples it each frame. Each cutscene
-- plays once per player: the server saves the ids it has seen. Points are plain { x, y, z }
-- tables so Lune specs check the timing. Skip's label is shared/Cutscene.TEXT.skip.
local CutscenePath = {}

CutscenePath.EASES = table.freeze({ "Linear", "Sine", "Quad", "Cut" }) -- Cut: no glide (reduced)

export type V3 = { x: number, y: number, z: number }
export type Key = { t: number, eye: V3, look: V3, ease: string?, caption: string?, title: string? }
export type Path = { id: string, keys: { Key }, hold: number }
export type Pose = { eye: V3, look: V3, caption: string?, title: string?, done: boolean }

local function v(x: number, y: number, z: number): V3
	return { x = x, y = y, z = z }
end
local function lerp(a: V3, b: V3, f: number): V3
	return v(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f, a.z + (b.z - a.z) * f)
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

return table.freeze(CutscenePath)
