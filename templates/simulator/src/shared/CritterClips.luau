--!strict
-- CritterClips (#1756 AN1): plays clips baked in Blender (tools/blender/critters/anim.py) on a
-- critter split into rigid segments. A rig module is { height, segments = { [name] = { centre,
-- pivot } }, clips = { [name] = { fps, loop, frames = { { [segment] = { x, y, z, qx, qy, qz,
-- qw } } } } } } in Roblox space, relative to the whole critter's centre, at its Blender size.
-- sample() blends two baked frames; offsets() turns a pose into one CFrame per segment (where
-- its mesh centre sits relative to the critter's centre) at any scale.
local CritterClips = {}

export type Pose = { [string]: { number } }

-- Seconds a clip runs (one full cycle for a loop).
function CritterClips.length(clip: any): number
	return math.max(0, #clip.frames - 1) / clip.fps
end

local function nlerp(a: { number }, b: { number }, t: number): { number }
	local dot = a[4] * b[4] + a[5] * b[5] + a[6] * b[6] + a[7] * b[7]
	local s = if dot < 0 then -1 else 1 -- the short way round
	local q = {}
	for i = 4, 7 do
		q[i - 3] = a[i] + (b[i] * s - a[i]) * t
	end
	local n = math.sqrt(q[1] ^ 2 + q[2] ^ 2 + q[3] ^ 2 + q[4] ^ 2)
	if n < 1e-9 then
		n = 1
	end
	return {
		a[1] + (b[1] - a[1]) * t,
		a[2] + (b[2] - a[2]) * t,
		a[3] + (b[3] - a[3]) * t,
		q[1] / n,
		q[2] / n,
		q[3] / n,
		q[4] / n,
	}
end

-- The pose `t` seconds in: loops wrap, one-shots hold their last frame. Segments a clip does
-- not move are left out (they sit at rest).
function CritterClips.sample(clip: any, t: number): Pose
	local frames, n = clip.frames, #clip.frames
	local at = math.max(0, t) * clip.fps
	if clip.loop and n > 1 then
		at %= n - 1
	end
	local i = math.min(math.floor(at), n - 1)
	local a, b, f = frames[i + 1], frames[math.min(i + 2, n)], math.min(at - i, 1)
	local pose = {}
	for seg, pa in a do
		local pb = b[seg] or pa
		pose[seg] = nlerp(pa, pb, f)
	end
	return pose
end

-- One CFrame per segment, at `scale` studs per baked unit: the pivot, the clip's move about it,
-- then back out to the mesh centre. `rbx` supplies CFrame (the engine's or a spec's).
function CritterClips.offsets(rbx: any, rig: any, pose: Pose, scale: number): { [string]: any }
	local CF = rbx.CFrame.new
	local out = {}
	for seg, s in rig.segments do
		local c, p = s.centre, s.pivot
		local m = pose[seg]
		if m then
			local move = CF(m[1] * scale, m[2] * scale, m[3] * scale, m[4], m[5], m[6], m[7])
			out[seg] = CF(p[1] * scale, p[2] * scale, p[3] * scale)
				* move
				* CF((c[1] - p[1]) * scale, (c[2] - p[2]) * scale, (c[3] - p[3]) * scale)
		else
			out[seg] = CF(c[1] * scale, c[2] * scale, c[3] * scale)
		end
	end
	return out
end

return table.freeze(CritterClips)
