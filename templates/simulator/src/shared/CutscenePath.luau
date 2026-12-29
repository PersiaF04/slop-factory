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
	next = "Next: %s - reach %d%% to 100%% %s",
	ready = "Your kite is ready. Catch the wind!",
	unlocked = "New island!",
})

-- Seconds. The camera flies ONE spline through the keys at a constant SPEED; each key
-- then holds for its dwell while the eye rocks slowly about the look point. The intro's
-- dwells are its shot lengths: 3 s on the hub, 4 on the next island, 2.5 on the far
-- tease and 1.5 back home (#1569).
CutscenePath.TIMING = table.freeze({ open = 3, leg = 4, tease = 2.5, home = 1.5, pause = 1.2 })
CutscenePath.HOLD = table.freeze({ zone = 1.6 }) -- zone: Motion.WORLD.hold's card time
CutscenePath.ISLANDS = 2 -- the intro's next island plus one further tease
CutscenePath.SPEED = 800 -- studs a second along the flight spline
CutscenePath.EASE_T = 0.8 -- seconds of smoothstep at the very start and end of the flight
CutscenePath.RAMP_T = 0.45 -- seconds of speed blend across each leg<->hold boundary
CutscenePath.ORBIT = 60 -- studs a second a hold's arc aims to run at (never a freeze)
CutscenePath.SWING = math.rad(26) -- the most a hold's arc sweeps about its look point

CutscenePath.LIFT = 35 -- studs a framed eye holds above an island's bounding top
CutscenePath.BACK = 0.6 -- of an island's half-width the eye pulls back, plus PAD studs
CutscenePath.PAD = 80 -- and this much further out along the approach line

type P3 = { x: number, y: number, z: number }
-- A zone model's bounding box, stamped beside CutsceneAt_ (the client can't box an
-- unstreamed Atomic model): parked eyes frame it from outside, never from inside.
export type Box = { centre: P3, size: P3, top: number }
export type V3 = { x: number, y: number, z: number, box: Box? }
export type Key = { eye: V3, look: V3, caption: string?, title: string? }
export type Shot = { eye: V3, look: V3 } -- where the camera already is
export type Spline = { pts: { V3 }, cum: { number }, len: number, ctrl: { number } }
-- The motion table over the eye spline's polyline: `t` the cum seconds at each point,
-- `v` the mid-edge speed between points, `ctrlT` the seconds at each control mark, and
-- `cap` the key each control span arrives at (for its caption).
export type Motion = {
	t: { number },
	v: { number },
	ctrlT: { number },
	cap: { number }, -- the key each span arrives at (its caption)
	kind: { string }, -- "leg" or "dwell" per span
	lookA: { number }, -- the look-spline control each span blends from
	lookB: { number }, -- and to (equal when the gaze holds)
	panA: { number }, -- the span's share of its pan, as a global 0..1 range
	panB: { number },
	keyMark: { number }, -- the eye control index each key sits on
	dirA: { V3 }, -- the gaze direction each span starts from (fixed, world space)
	dirB: { V3 }, -- and ends at (same table = locked gaze)
	lenA: { number }, -- the look distances those directions were measured at
	lenB: { number },
}
export type Path = {
	id: string,
	keys: { Key },
	dwells: { number }, -- hold seconds at each key; the last is the end hold
	spline: { eye: Spline, look: Spline },
	motion: Motion?,
	legSpeed: number,
	total: number, -- seconds
	hold: number, -- the last key's measured hold
	reduced: boolean?,
}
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

local function dist(a: V3, b: V3): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
end

-- The flat unit direction from a to b (x/z), or +z when they share a column.
local function flat(a: V3, b: V3): V3
	local dx, dz = b.x - a.x, b.z - a.z
	local len = math.sqrt(dx * dx + dz * dz)
	return if len > 1e-6 then v(dx / len, 0, dz / len) else v(0, 0, 1)
end

-- (The eased ends of a leg integrate the smoothstep speed curve: x^3 - x^4/2 of it.)
local SUBDIV = 24 -- polyline points per spline segment: the arc-length table's grain

-- One centripetal Catmull-Rom span, p1 -> p2 at s in [0,1] (Barry-Goldman, alpha = 0.5:
-- no loops or overshoot between the islands' wide-spaced keys).
local function crseg(p0: V3, p1: V3, p2: V3, p3: V3, s: number): V3
	local t1 = math.max(dist(p0, p1) ^ 0.5, 1e-4)
	local t2 = t1 + math.max(dist(p1, p2) ^ 0.5, 1e-4)
	local t3 = t2 + math.max(dist(p2, p3) ^ 0.5, 1e-4)
	local t = t1 + (t2 - t1) * s
	local function blend(a: V3, b: V3, ta: number, tb: number): V3
		local w = math.max(tb - ta, 1e-9)
		local fa, fb = (tb - t) / w, (t - ta) / w
		return v(a.x * fa + b.x * fb, a.y * fa + b.y * fb, a.z * fa + b.z * fb)
	end
	local a1 = blend(p0, p1, 0, t1)
	local a2 = blend(p1, p2, t1, t2)
	local a3 = blend(p2, p3, t2, t3)
	local b1 = blend(a1, a2, 0, t2)
	local b2 = blend(a2, a3, t1, t3)
	return blend(b1, b2, t1, t2)
end

-- The spline through `points` as a dense polyline with a precomputed length table:
-- `cum[k]` is the arc length at `pts[k]` and `ctrl[i]` the arc position of key i, so a
-- flight leg measures constant speed along the curve.
local function spline(points: { V3 }): Spline
	local pts: { V3 }, cum: { number }, ctrl: { number } = { points[1] }, { 0 }, { 0 }
	local function push(q: V3)
		cum[#cum + 1] = cum[#cum] + dist(pts[#pts], q)
		pts[#pts + 1] = q
	end
	for i = 1, #points - 1 do
		local p0 = points[math.max(i - 1, 1)]
		local p1, p2 = points[i], points[i + 1]
		local p3 = points[math.min(i + 2, #points)]
		for j = 1, SUBDIV - 1 do
			push(crseg(p0, p1, p2, p3, j / SUBDIV))
		end
		push(p2)
		ctrl[i + 1] = cum[#cum]
	end
	return { pts = pts, cum = cum, len = cum[#cum], ctrl = ctrl }
end

-- The polyline point at arc position `u` (bisected length table, linear between samples).
local function splineAt(sp: Spline, u: number): V3
	local cum, pts = sp.cum, sp.pts
	local lo, hi = 1, #pts
	while lo < hi - 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= u then
			lo = mid
		else
			hi = mid
		end
	end
	local top = math.min(lo + 1, #pts)
	local span = math.max(cum[top] - cum[lo], 1e-9)
	return lerp(pts[lo], pts[top], math.clamp((u - cum[lo]) / span, 0, 1))
end

-- Rotate an XZ offset by `a` around the origin.
local function rot2(x: number, z: number, a: number): (number, number)
	local ca, sa = math.cos(a), math.sin(a)
	return x * ca - z * sa, x * sa + z * ca
end

-- The eye spline's control points: a held key gets two shoulders — its eye rotated
-- +/-theta about the look point — so the hold is an arc of the SAME spline: the camera
-- swings through the key and back out, never stopping. A key without a dwell adds one
-- point. `cap` is the key each span arrives at (its caption); `lookA`/`lookB` the look
-- blend's endpoints as KEY indices: the gaze retargets through a hold's out-half and
-- is locked during legs, so the look never sweeps at flight speed (the whip). The
-- look spline rides each key's look ONCE (coincident controls poison a Catmull-Rom
-- tangent).
local function controls(
	keys: { Key },
	dwells: { number }
): (
	{ V3 }, -- eyeC
	{ V3 }, -- lookC
	{ string }, -- kind
	{ number }, -- cap
	{ number }, -- lookA
	{ number }, -- lookB
	{ number }, -- panA
	{ number }, -- panB
	{ number }, -- share
	{ number }, -- turnR
	{ number }, -- keyMark
	{ number }, -- panRate
	{ V3 }, -- dirA
	{ V3 }, -- dirB
	{ number }, -- lenA
	{ number } -- lenB
)
	-- each key's look once (coincident controls poison a Catmull-Rom tangent)
	local lookC, lookIdx = {}, {}
	for i, k in keys do
		if #lookC == 0 or lookC[#lookC] ~= k.look then
			table.insert(lookC, k.look)
		end
		lookIdx[i] = #lookC
	end
	local eyeC, kind, cap, lookA, lookB, panA, panB, share, turnR, keyMark, panRate =
		{}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
	local dirA, dirB, lenA, lenB = {}, {}, {}, {}
	-- the gaze is a direction+length measured from the key eye where it was set —
	-- a locked span holds ONE view direction while the eye moves (a fast leg can
	-- never whip past a look point), a pan slerps between fixed directions; both
	-- are continuous across every span boundary by construction
	local gazeDir, gazeLen
	do
		local e =
			v(lookC[1].x - keys[1].eye.x, lookC[1].y - keys[1].eye.y, lookC[1].z - keys[1].eye.z)
		local l = dist(e, v(0, 0, 0))
		gazeDir = if l > 1e-6 then v(e.x / l, e.y / l, e.z / l) else v(0, 0, -1)
		gazeLen = math.max(l, 1e-6)
	end
	for i, k in keys do
		local d = dwells[i] or 0
		local pts
		local turnRi = math.huge -- the hold loop's radius; caps dwell turn rate
		local loopLo, loopHi -- the pts range that is the hold's loop (pads outside)
		local enterDir, enterLen = gazeDir, gazeLen
		-- a held previous key pans ahead to this key's look, so its leg arrives
		-- already locked; with no hold to pre-pan in, the pan to THIS key's look
		-- spreads across the leg AND the hold — a fast leg never whips round alone
		local prevHeld = i == 1 or (dwells[i - 1] or 0) > 0.05
		if d > 0.05 then
			local pk, nk = keys[i - 1], keys[i + 1]
			-- the real incoming chord ends at the last emitted control point,
			-- not pk.eye (a loop or drift may have offset it)
			local prevEnd = eyeC[#eyeC] or (pk and pk.eye) or k.eye
			if pk and not nk then
				-- the last hold is a settle: drift on through the key along the
				-- arrival direction, padded out so a long leg chord doesn't slam
				-- the settle's short chords (CR wiggle)
				local ax, ay, az = k.eye.x - prevEnd.x, k.eye.y - prevEnd.y, k.eye.z - prevEnd.z
				local al = math.sqrt(ax * ax + ay * ay + az * az)
				if al < 1e-6 then
					ay, al = -1, 1
				end
				ax, ay, az = ax / al, ay / al, az / al
				local p = math.clamp(d * CutscenePath.ORBIT * 0.25, 4, 30)
				pts = {}
				local dsh = 8 * p
				while dsh > p * 1.5 do
					if dsh < al * 0.8 then
						table.insert(
							pts,
							v(k.eye.x - ax * dsh, k.eye.y - ay * dsh, k.eye.z - az * dsh)
						)
					end
					dsh /= 2
				end
				table.insert(pts, k.eye)
				table.insert(pts, v(k.eye.x + ax * p, k.eye.y + ay * p, k.eye.z + az * p))
			elseif pk and nk then
				-- the hold is a LOOP through the key: a circle tangent to the
				-- incoming leg at the key, sweeping the tour's turn, exiting facing
				-- the outgoing leg — tangents match by construction, so the spline
				-- never kinks however opposed the legs are
				local ix, iz = k.eye.x - prevEnd.x, k.eye.z - prevEnd.z
				local ox, oz = nk.eye.x - k.eye.x, nk.eye.z - k.eye.z
				local il = math.sqrt(ix * ix + iz * iz)
				local ol = math.sqrt(ox * ox + oz * oz)
				if il < 1e-6 or ol < 1e-6 then
					-- a degenerate leg (arrival or departure near-vertical): drift
					-- on through the key along the arrival, bending onto the out
					-- chord — the same pad-then-ramp shape as the loop branch
					local ax, ay, az = k.eye.x - prevEnd.x, k.eye.y - prevEnd.y, k.eye.z - prevEnd.z
					local al = math.sqrt(ax * ax + ay * ay + az * az)
					if al < 1e-6 then
						ax, ay, az, al = 0, -1, 0, 1
					end
					ax, ay, az = ax / al, ay / al, az / al
					local w = math.clamp(d * CutscenePath.ORBIT * 0.25, 4, 24)
					turnRi = 2 * w -- the drift bend's rough radius
					pts = {}
					local dsh = 8 * w
					while dsh > w * 1.5 do
						if dsh < al * 0.8 then
							table.insert(
								pts,
								v(k.eye.x - ax * dsh, k.eye.y - ay * dsh, k.eye.z - az * dsh)
							)
						end
						dsh /= 2
					end
					table.insert(pts, k.eye)
					-- the drift's bend runs ~20 deg per mark (the loop's spacing),
					-- chords doubling out; marks aim at the key itself, so the
					-- path lands on the out chord and the leg's handoff doesn't kink
					local tx, ty, tz = nk.eye.x - k.eye.x, nk.eye.y - k.eye.y, nk.eye.z - k.eye.z
					local tl0 = math.sqrt(tx * tx + ty * ty + tz * tz)
					local ex, ey, ez = tx / tl0, ty / tl0, tz / tl0
					local bend = math.acos(math.clamp(ax * ex + ay * ey + az * ez, -1, 1))
					local marks = math.max(4, math.floor(bend / 0.35 + 0.5))
					local px, py, pz, step = k.eye.x, k.eye.y, k.eye.z, w
					for q = 1, marks + 4 do
						local f = math.min(q / marks, 1)
						local bx, by, bz = nk.eye.x - px, nk.eye.y - py, nk.eye.z - pz
						local bl = math.sqrt(bx * bx + by * by + bz * bz)
						if bl < step * 3 then
							break
						end
						bx, by, bz = bx / bl, by / bl, bz / bl
						local dx, dy, dz =
							ax + (bx - ax) * f, ay + (by - ay) * f, az + (bz - az) * f
						local dl = math.sqrt(dx * dx + dy * dy + dz * dz)
						px, py, pz = px + dx / dl * step, py + dy / dl * step, pz + dz / dl * step
						table.insert(pts, v(px, py, pz))
						step *= 1.4
					end
				else
					ix, iz, ox, oz = ix / il, iz / il, ox / ol, oz / ol
					-- signed turn the loop must make: cross>0 turns left (+rotation)
					local cross = ix * oz - iz * ox
					local s = if cross >= 0 then 1 else -1
					local turn = math.acos(math.clamp(ix * ox + iz * oz, -1, 1))
					local R = math.clamp(d * CutscenePath.ORBIT / 3, 18, 80)
					turnRi = R
					-- perp in the turn direction: for s=+1 the centre is left of dIn
					local cx, cz = k.eye.x - iz * R * s, k.eye.z + ix * R * s
					-- the key's offset from the centre; the loop sweeps at least
					-- `turn`, then keeps going until its exit tangent faces the
					-- next key dead on — no bend where the loop hands off
					local a0 = math.atan2(k.eye.z - cz, k.eye.x - cx)
					local function markAt(u: number): (number, number)
						local lx, lz = rot2(R, 0, a0 + s * u)
						return cx + lx, cz + lz
					end
					-- cross2D of (next key - mark) x (tangent); 0 = tangent on chord
					local function crossAt(u: number): number
						local px, pz = markAt(u)
						local phi = a0 + s * u
						local tx, tz = -s * math.sin(phi), s * math.cos(phi)
						return (nk.eye.x - px) * tz - (nk.eye.z - pz) * tx
					end
					local sweep = turn + math.clamp(d * CutscenePath.ORBIT / (2 * R), 0.3, 1.1)
					-- scan for the first root past `turn` with the tangent pointing
					-- TOWARD the key, then bisect it; fall back to the fixed sweep
					local lo, hi = -1, -1
					local prevC = crossAt(turn)
					for u = turn + 0.05, turn + 2 * math.pi, 0.05 do
						local c = crossAt(u)
						if prevC * c <= 0 then
							local px, pz = markAt(u)
							local phi = a0 + s * u
							if
								(nk.eye.x - px) * -s * math.sin(phi)
									+ (nk.eye.z - pz) * s * math.cos(phi)
								> 0
							then
								lo, hi = u - 0.05, u
								break
							end
						end
						prevC = c
					end
					if lo > 0 then
						for _ = 1, 24 do
							local mid = (lo + hi) / 2
							if crossAt(lo) * crossAt(mid) <= 0 then
								hi = mid
							else
								lo = mid
							end
						end
						sweep = (lo + hi) / 2
					end
					-- loop mark spacing; the legs pad toward it geometrically so a
					-- long leg chord never slams into a short loop chord (CR wiggle)
					local marks = math.max(8, math.floor(sweep / 0.35 + 0.5)) -- ~20 deg per mark
					local w = R * sweep / marks
					pts = {}
					-- approach pads: spread the arrival (climb included) over ~15w,
					-- chords halving down to the loop's mark spacing, along the
					-- real incoming chord so leg, pads and loop tangent all agree
					local ax, ay, az = k.eye.x - prevEnd.x, k.eye.y - prevEnd.y, k.eye.z - prevEnd.z
					local al = math.sqrt(ax * ax + ay * ay + az * az)
					if al > 1e-6 then
						ax, ay, az = ax / al, ay / al, az / al
						for q = 3, 0, -1 do
							local dsh = w * 2 ^ q
							if dsh < al * 0.8 then
								-- y eases quadratically flat into the key so the
								-- arrival pitch matches the loop's flat tangent
								local dy = ay * dsh * math.min(dsh / (4 * w), 1)
								table.insert(
									pts,
									v(k.eye.x - ax * dsh, k.eye.y - dy, k.eye.z - az * dsh)
								)
							end
						end
					end
					loopLo = #pts + 1
					for q = 0, marks do -- the key, then the loop's marks
						if q == 0 then
							table.insert(pts, k.eye)
						else
							local lx, lz = rot2(R, 0, a0 + s * sweep * q / marks)
							table.insert(pts, v(cx + lx, k.eye.y, cz + lz))
						end
					end
					loopHi = #pts
					-- exit ramp: the first marks keep the loop's flat tangent and
					-- bend onto the 3D chord to the next key over ~4 steps, then
					-- chords double back up to leg length — no pitch kink
					local m8 = pts[#pts]
					local ex, ey, ez = nk.eye.x - m8.x, nk.eye.y - m8.y, nk.eye.z - m8.z
					local el = math.sqrt(ex * ex + ey * ey + ez * ez)
					if el > 1e-6 then
						ex, ey, ez = ex / el, ey / el, ez / el
						local phi = a0 + s * sweep
						local tx, tz = -s * math.sin(phi), s * math.cos(phi)
						local px, py, pz = m8.x, m8.y, m8.z
						local step, q = w, 0
						repeat
							q += 1
							local f = math.min(q / 4, 1)
							local dx, dy, dz = tx + (ex - tx) * f, ey * f, tz + (ez - tz) * f
							local dl = math.sqrt(dx * dx + dy * dy + dz * dz)
							px, py, pz =
								px + dx / dl * step, py + dy / dl * step, pz + dz / dl * step
							table.insert(pts, v(px, py, pz))
							step *= 2
						until (nk.eye.x - px) * ex
								+ (nk.eye.y - py) * ey
								+ (nk.eye.z - pz) * ez
							< step * 3
					end
				end
			else -- an eye over its look: a small drift keeps the hold moving
				local ax, ay, az = 1, 0, 0
				local al = 1
				if nk then
					ax, ay, az = nk.eye.x - k.eye.x, nk.eye.y - k.eye.y, nk.eye.z - k.eye.z
					al = math.sqrt(ax * ax + ay * ay + az * az)
					if al > 1e-6 then
						ax, ay, az = ax / al, ay / al, az / al
					else
						ax, ay, az, al = 1, 0, 0, 1
					end
				end
				local p = math.clamp(d * CutscenePath.ORBIT * 0.25, 4, 30)
				pts = { v(k.eye.x - ax * p, k.eye.y - ay * p, k.eye.z - az * p), k.eye }
				local dsh = p
				while dsh * 2 < al * 0.8 do
					table.insert(pts, v(k.eye.x + ax * dsh, k.eye.y + ay * dsh, k.eye.z + az * dsh))
					dsh *= 2
				end
			end
		else
			pts = { k.eye }
		end
		-- when the arrival pan rides the whole block (no held key before this one)
		-- its fractions follow each span's chord share, roughly its share of time
		local blockLen = 0
		if not prevHeld then
			local last = eyeC[#eyeC] or k.eye
			for _, p in pts do
				blockLen += dist(p, last)
				last = p
			end
		end
		for j, p in pts do
			if #eyeC > 0 then
				local isLeg = j == 1
				table.insert(kind, if isLeg then "leg" else "dwell")
				table.insert(cap, i)
				-- pans happen ONLY inside holds (or spread leg+hold when no held
				-- key came before): a hold sweeps the gaze to the next key's look
				-- over its whole arc; a leg just carries whatever the last hold
				-- set. Each pan's fractions are re-shared by measured span times
				-- once the envelope exists (build).
				local a, b = lookIdx[i], lookIdx[i]
				local da, db, la, lb = enterDir, enterDir, enterLen, enterLen
				local target = if not prevHeld then lookIdx[i] else lookIdx[math.min(i + 1, #keys)]
				-- measure the target direction from where the pan actually lands:
				-- the block's last mark (a settle drifts well past the key eye)
				local restEye = pts[#pts]
				local te = v(
					lookC[target].x - restEye.x,
					lookC[target].y - restEye.y,
					lookC[target].z - restEye.z
				)
				local tl = dist(te, v(0, 0, 0))
				local td = if tl > 1e-6 then v(te.x / tl, te.y / tl, te.z / tl) else enterDir
				if not prevHeld or not isLeg then
					b, db, lb = target, td, math.max(tl, 1e-6)
				end
				-- the pan's angular rate over its window; the envelope then bounds
				-- orbit swing + pan together inside the view-turn bound
				local rate = 0
				if da ~= db and d > 1e-6 then
					local dot = da.x * db.x + da.y * db.y + da.z * db.z
					local window = if prevHeld then d else d + blockLen / 60
					rate = math.acos(math.clamp(dot, -1, 1)) / math.max(window, 0.05)
				end
				table.insert(lookA, a)
				table.insert(lookB, b)
				table.insert(dirA, da)
				table.insert(dirB, db)
				table.insert(lenA, la)
				table.insert(lenB, lb)
				table.insert(panA, 0)
				table.insert(panB, 1)
				table.insert(share, if isLeg then 1 else #pts - 1)
				-- pads run ~4x straighter than the loop's marks
				local onLoop = loopLo ~= nil and j - 1 >= loopLo and j - 1 <= loopHi
				table.insert(
					turnR,
					if isLeg then math.huge elseif onLoop then turnRi else 4 * turnRi
				)
				table.insert(panRate, rate)
				gazeDir, gazeLen = db, lb
			end
			table.insert(eyeC, p)
			if p == k.eye then
				keyMark[i] = #eyeC
			end
		end
	end
	return eyeC,
		lookC,
		kind,
		cap,
		lookA,
		lookB,
		panA,
		panB,
		share,
		turnR,
		keyMark,
		panRate,
		dirA,
		dirB,
		lenA,
		lenB
end

-- The span index at arc position `s` (ctrl[j] is span j's start mark).
local function spanIndex(ctrl: { number }, s: number): number
	local j = 1
	for i = 2, #ctrl - 1 do
		if ctrl[i] <= s then
			j = i
		end
	end
	return j
end

-- Splines + the motion table: a continuous speed envelope over the composite arc —
-- legs at `legSpeed`, hold arcs at their own drift speed, linear blends across every
-- boundary and a slow ramp to/from rest at the very ends. Position is C1 (spline),
-- speed is continuous (envelope), so no frame ever snaps or stalls.
local function build(id: string, keys: { Key }, dwells: { number }, legSpeed: number): Path
	local eyeC, lookC, kind, cap, lookA, lookB, panA, panB, share, turnR, keyMark, panRate, dirA, dirB, lenA, lenB =
		controls(keys, dwells)
	local eye, look = spline(eyeC), spline(lookC)
	local ctrl, cum = eye.ctrl, eye.cum
	local m = #ctrl - 1 -- one span per control gap
	local sv = table.create(m, legSpeed)
	for j = 1, m do
		if kind[j] == "dwell" then
			local want = math.max((dwells[cap[j]] or 0) / share[j], 0.05)
			sv[j] = math.clamp((ctrl[j + 1] - ctrl[j]) / want, 25, 400)
		end
	end
	-- speed at arc s: the span's speed. A LEG carries all the boundary work — its
	-- head ramps in from the previous span's speed and its tail down toward the
	-- next's — while a hold's arc stays flat, so no speed ever bleeds into a gaze
	-- pan. The path's own ends ramp to/from a crawl, and a near pass by the span's
	-- subject slows to a glide: tangential speed stays under ~80 deg/s of view
	-- turn, so the camera never whips past its look point.
	local function vAt(s: number, dir: V3): number
		local j = spanIndex(ctrl, s)
		-- turn-rate cap: a hold's loop turns ~v/R rad/s; ~1.0*R keeps it under ~60 deg/s
		local speed = math.min(sv[j], turnR[j])
		if kind[j] == "leg" then
			local spanLen = math.max(ctrl[j + 1] - ctrl[j], 1e-9)
			local wIn =
				math.min(CutscenePath.RAMP_T * ((sv[j - 1] or sv[j]) + sv[j]) / 4, spanLen * 0.45)
			local into = s - ctrl[j]
			if into < wIn then
				speed = (sv[j - 1] or sv[j]) + (sv[j] - (sv[j - 1] or sv[j])) * into / wIn
			end
			local wOut =
				math.min(CutscenePath.RAMP_T * (sv[j] + (sv[j + 1] or sv[j])) / 4, spanLen * 0.45)
			local out = ctrl[j + 1] - s
			if out < wOut then
				speed = (sv[j + 1] or sv[j]) + (sv[j] - (sv[j + 1] or sv[j])) * out / wOut
			end
		end
		-- the path's own ends ramp to/from a crawl — an upper bound inside the
		-- first/last span only, never an override: a hold near the path's end
		-- keeps its own dwell speed and the leg's tail blend hands off to it
		local w0 = math.min(CutscenePath.EASE_T * sv[1] / 4, ctrl[2] - ctrl[1])
		if s < w0 then
			speed = math.min(speed, 4 + (sv[1] - 4) * s / w0)
		end
		local wN = math.min(CutscenePath.EASE_T * sv[m] / 4, ctrl[m + 1] - ctrl[m])
		if s > eye.len - wN then
			speed = math.min(speed, 4 + (sv[m] - 4) * (eye.len - s) / wN)
		end
		-- slow-in: |v x u|/d bounds the view's angular rate at each subject the
		-- camera nears — in a hold BOTH ends of the gaze pan (the pan itself spends
		-- part of the budget); in a leg, just the destination's look. A head-on
		-- approach (the cross ~0) never caps
		local at = splineAt(eye, s)
		local rate = math.max(1.35 - panRate[j], 0.25)
		local subjects: { V3 } = if kind[j] == "dwell"
			then { lookC[lookA[j]], lookC[lookB[j]] }
			else { lookC[lookB[j]] }
		for _, subj in subjects do
			local rx, ry, rz = subj.x - at.x, subj.y - at.y, subj.z - at.z
			local dd = math.sqrt(rx * rx + ry * ry + rz * rz)
			if dd > 1e-3 then
				local sin = math.sqrt(
					(dir.y * rz - dir.z * ry) ^ 2
						+ (dir.z * rx - dir.x * rz) ^ 2
						+ (dir.x * ry - dir.y * rx) ^ 2
				) / dd
				speed = math.min(speed, math.max(rate * dd / math.max(sin, 1e-3), dd * 0.8))
			end
		end
		return math.max(speed, 4)
	end
	-- integrate the envelope into a cum-seconds table over the polyline
	local function integrate()
		local t, vEdge, spanT = { 0 }, {}, table.create(m, 0)
		for k = 1, #eye.pts - 1 do
			local e = v(
				eye.pts[k + 1].x - eye.pts[k].x,
				eye.pts[k + 1].y - eye.pts[k].y,
				eye.pts[k + 1].z - eye.pts[k].z
			)
			local el = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z)
			local vm = vAt(
				(cum[k] + cum[k + 1]) / 2,
				if el > 1e-9 then v(e.x / el, e.y / el, e.z / el) else v(0, 0, 1)
			)
			vEdge[k] = vm
			t[k + 1] = t[k] + (cum[k + 1] - cum[k]) / vm
			spanT[spanIndex(ctrl, cum[k])] += t[k + 1] - t[k]
		end
		return t, vEdge, spanT
	end
	local t, vEdge, spanT = integrate()
	-- a hold's arc loses time to the subject cap: rescale its speed until the
	-- measured half-spans run their half of the dwell (time ~1/speed converges fast)
	for _ = 1, 3 do
		local off = false
		for j = 1, m do
			if kind[j] == "dwell" then
				local want = math.max((dwells[cap[j]] or 0) / share[j], 0.02)
				if math.abs(spanT[j] - want) > want * 0.04 then
					sv[j] = math.clamp(sv[j] * spanT[j] / want, 4, legSpeed)
					off = true
				end
			end
		end
		if not off then
			break
		end
		t, vEdge, spanT = integrate()
	end
	local ctrlT = { 0 }
	for j = 1, m do
		ctrlT[j + 1] = ctrlT[j] + spanT[j]
	end
	-- a pan whose window is too short for its turn (a fast leg + short hold can
	-- squeeze ~90 degrees into under a second) folds in following spans that are
	-- already locked on the pan's END direction — the gaze just keeps rotating
	-- toward where they were looking anyway, so the extension snaps nothing
	local j0 = 1
	while j0 <= m do
		if dirA[j0] ~= dirB[j0] then
			local j1, tot = j0, 0
			while j1 <= m and dirA[j1] ~= dirB[j1] do
				tot += spanT[j1]
				j1 += 1
			end
			local da, db = dirA[j0], dirB[j0]
			local ang = math.acos(math.clamp(da.x * db.x + da.y * db.y + da.z * db.z, -1, 1))
			while
				tot < ang / 1.4 -- the mean rate whose smoothstep peak stays under 90 deg/s
				and j1 <= m
				and dirA[j1] == dirB[j1]
				and dirA[j1] == db
			do
				dirA[j1], dirB[j1] = da, db
				tot += spanT[j1]
				j1 += 1
			end
			j0 = j1
		else
			j0 += 1
		end
	end
	-- re-share each pan by its spans' measured times: a fast leg covers most of a
	-- pan's ARC in little of its TIME, and panning in time is what bounds the rate
	j0 = 1
	while j0 <= m do
		if dirA[j0] ~= dirB[j0] then
			local j1, tot = j0, 0
			while j1 <= m and dirA[j1] ~= dirB[j1] do
				tot += spanT[j1]
				j1 += 1
			end
			local acc = 0
			for j = j0, j1 - 1 do
				panA[j] = acc / math.max(tot, 1e-9)
				acc += spanT[j]
				panB[j] = acc / math.max(tot, 1e-9)
			end
			j0 = j1
		else
			j0 += 1
		end
	end
	local hold = 0
	for j = 1, m do
		if kind[j] == "dwell" and cap[j] == #keys then
			hold += spanT[j]
		end
	end
	return {
		id = id,
		keys = keys,
		dwells = dwells,
		spline = { eye = eye, look = look },
		ctrl = eyeC,
		motion = {
			t = t,
			v = vEdge,
			ctrlT = ctrlT,
			cap = cap,
			kind = kind,
			lookA = lookA,
			lookB = lookB,
			panA = panA,
			panB = panB,
			keyMark = keyMark,
			dirA = dirA,
			dirB = dirB,
			lenA = lenA,
			lenB = lenB,
		},
		legSpeed = legSpeed,
		total = t[#t],
		hold = hold,
	}
end

-- A path: the timeline is a hold arc at each key, then a flight leg to the next key's
-- group. `seconds` pins the whole flight's time (a race flyover filling its count).
local function fly(id: string, keys: { Key }, dwells: { number }, seconds: number?): Path
	local path = build(id, keys, dwells, CutscenePath.SPEED)
	if seconds and path.total > 0 then
		path = build(id, keys, dwells, path.legSpeed * path.total / seconds)
	end
	return path
end

-- A hand-built path (the specs make these): splines and legs derived like intro/zone's.
function CutscenePath.path(id: string, keys: { Key }, dwells: { number }, seconds: number?): Path
	return fly(id, keys, dwells, seconds)
end

-- After the prefetch moves key eyes (spherecast park, outside() guard), rebuild the
-- whole motion — the flight must pass through the adjusted positions.
function CutscenePath.refly(path: Path)
	local rebuilt = build(path.id, path.keys, path.dwells, path.legSpeed)
	path.spline, path.motion, path.total, path.hold =
		rebuilt.spline, rebuilt.motion, rebuilt.total, rebuilt.hold
end

-- A path is usable when every key has a dwell and it carries a motion table.
function CutscenePath.validate(path: Path): (boolean, string?)
	local keys = path.keys
	if #keys == 0 or #path.dwells ~= #keys then
		return false, `{path.id}: one dwell per key`
	end
	if not path.motion or not path.spline then
		return false, `{path.id}: no flight between its keys`
	end
	if path.hold < 0 then
		return false, `{path.id}: a negative hold`
	end
	return true, nil
end

function CutscenePath.duration(path: Path): number
	return path.total
end

-- The camera at `t` seconds in: one arc-length sweep over the composite spline — hold
-- arcs orbiting their look point, flight legs between keys — under a continuous speed
-- envelope, so no frame snaps or stalls. A key's caption leads its approach leg.
function CutscenePath.sample(path: Path, t: number): Pose
	local last = path.keys[#path.keys]
	local mot = path.motion :: Motion
	if t >= path.total then
		return {
			eye = last.eye,
			look = last.look,
			caption = last.caption,
			title = last.title,
			done = true,
		}
	end
	local time = mot.t
	local lo, hi = 1, #time
	while lo < hi - 1 do
		local mid = (lo + hi) // 2
		if time[mid] <= t then
			lo = mid
		else
			hi = mid
		end
	end
	local sp = path.spline.eye
	local s = math.min(sp.cum[lo] + mot.v[lo] * (t - time[lo]), sp.cum[lo + 1])
	local j = spanIndex(sp.ctrl, s)
	local k = path.keys[mot.cap[j]]
	if path.reduced then
		return { eye = k.eye, look = k.look, caption = k.caption, title = k.title, done = false }
	end
	-- pans pace in TIME, not arc: the speed envelope accelerates through a span,
	-- so arc-fraction pans compress into its fast tail and whip the gaze
	local f = math.clamp((t - mot.ctrlT[j]) / math.max(mot.ctrlT[j + 1] - mot.ctrlT[j], 1e-9), 0, 1)
	f = mot.panA[j] + f * (mot.panB[j] - mot.panA[j])
	f = f * f * (3 - 2 * f)
	local eye = splineAt(sp, s)
	local look
	local da, db = mot.dirA[j], mot.dirB[j]
	local len = mot.lenA[j] + f * (mot.lenB[j] - mot.lenA[j])
	if da == db then
		look = add(eye, v(da.x * len, da.y * len, da.z * len))
	else
		-- the pan slerps between FIXED directions measured where each gaze was
		-- set — a pure rotation at a bounded rate, continuous at span boundaries
		local ang = math.acos(math.clamp(da.x * db.x + da.y * db.y + da.z * db.z, -1, 1))
		local dir
		if ang < 1e-4 then
			dir = da
		else
			local sa, sb =
				math.sin((1 - f) * ang) / math.sin(ang), math.sin(f * ang) / math.sin(ang)
			dir = v(da.x * sa + db.x * sb, da.y * sa + db.y * sb, da.z * sa + db.z * sb)
		end
		look = add(eye, v(dir.x * len, dir.y * len, dir.z * len))
	end
	return {
		eye = eye,
		look = look,
		caption = k.caption,
		title = k.title,
		done = false,
	}
end

-- Reduced motion: the same beats and captions, each a hard cut instead of a flight.
function CutscenePath.reduced(path: Path): Path
	return {
		id = path.id,
		keys = table.clone(path.keys),
		dwells = path.dwells,
		spline = path.spline,
		motion = path.motion,
		legSpeed = path.legSpeed,
		total = path.total,
		hold = path.hold,
		reduced = true,
	}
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

-- The first-join fly-over: dwell 3 s high over the hub, fly to the NEXT island to unlock
-- (`islands[1]`, in Config's unlock order, with its Breeze goal on the caption) and hold
-- 4 s, a 2.5 s tease of one further island, then home to the camera's own view (#1569).
function CutscenePath.intro(hub: V3, islands: { Island }, home: Shot): Path
	local T = CutscenePath.TIMING
	local keys: { Key } = {
		{ eye = add(hub, v(0, 160, 200)), look = hub, caption = CutscenePath.TEXT.welcome },
	}
	local dwells = { T.open }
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
		table.insert(keys, { eye = eye, look = look, caption = caption })
		table.insert(dwells, if i == 1 then T.leg else T.tease)
	end
	table.insert(keys, { eye = home.eye, look = home.look, caption = CutscenePath.TEXT.ready })
	table.insert(dwells, T.home)
	return fly("intro", keys, dwells)
end

-- A zone unlock: up through the clouds from `home`, a glide to the island and its name card.
function CutscenePath.zone(zoneId: string, name: string, island: V3, home: Shot): Path
	local toward = flat(home.eye, island)
	local up = add(home.eye, v(0, 60, 0))
	local near, look = frame(island, toward)
	return fly(CutscenePath.zoneId(zoneId), {
		{ eye = home.eye, look = home.look },
		{ eye = up, look = look },
		{ eye = near, look = look, caption = name, title = CutscenePath.TEXT.unlocked },
	}, { 0, CutscenePath.TIMING.pause, CutscenePath.HOLD.zone })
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
	local rayLen = math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
	if rayLen < 1e-6 then
		return eye
	end
	local gap = clear :: number -- non-nil past the guard above
	local t = math.clamp(gap - CutscenePath.PARK_PAD, CutscenePath.PARK_MIN, rayLen) / rayLen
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
