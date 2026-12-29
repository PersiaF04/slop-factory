--!strict
-- RaceCourse (#1756 R2, #1862): the tube the world was missing — client-drawn like Ring
-- Rush (the server holds no ring parts). CHECKPOINTS big rings stand on the track's
-- closed spline, built once in RaceTrack.origin's frame (the one RaceFly flies), with
-- faint guide cylinders between them. The next checkpoint ring lights bright, the
-- one after dimmer, the rest faint — `next` rides the race sync, so every racer sees
-- their own. The course stays dressed faint between rounds.
-- A cross-map lap (#1756) is built as one Leg model per checkpoint (its ring plus the
-- guides to the next ring, a chord every GUIDE_STEP studs so the tube bends with the
-- spline instead of cutting corners through islands). While racing only the legs in
-- WINDOW around the next ring stay parented: the racer needs the nearby tube, not ~400
-- parts across the map.
-- Endless tracks (#1756): the course draws whichever track the race sync names (RaceTrackGen
-- ids), tearing down the old legs and laying the new ones when it changes.
local RaceCourse = {}

RaceCourse.GUIDE = "#8fd3ff" -- the faint sky tube between rings
RaceCourse.GUIDE_STEP = 60 -- studs per guide chord
RaceCourse.WINDOW = { behind = 1, ahead = 3 } -- legs shown around the next ring while racing

-- Whether leg `k` of `n` shows with `nextCp` next (0: between rounds, every leg shows).
function RaceCourse.shown(k: number, nextCp: number, n: number): boolean
	if nextCp <= 0 then
		return true
	end
	local ahead = (k - nextCp) % n -- legs from the next ring onward, wrapping the line
	return ahead <= RaceCourse.WINDOW.ahead or n - ahead <= RaceCourse.WINDOW.behind
end

function RaceCourse.mount(env: any, remotes: any, pad: BasePart, B: any)
	local rbx = env.rbx
	local Sim = game:GetService("ReplicatedStorage").Simulator -- here, so specs can require
	local S = require(Sim.RaceTrack)
	local Gen = require(Sim.RaceTrackGen)
	-- B = client/RingBodies (injected: specs can't evaluate script.Parent)
	local v = rbx.Vector3.new
	-- RaceTrack.origin: the one transform the server, the flyer and this share (#1902).
	local origin = S.origin(pad, rbx.CFrame)
	local field = rbx.Instance.new("Folder")
	field.Name, field.Parent = "RaceCourse", workspace
	-- The disc and guide cylinders' axis is X; tilt turns it onto the ring normal (Z).
	local tilt = rbx.CFrame.Angles(0, math.pi / 2, 0)
	local rings: { any }, legs: { any }, built: string? = {}, {}, nil
	local function build(id: string)
		local src = Gen.get(Gen.find(id) or 1)
		if built == src.id then
			return
		end
		built = src.id
		for _, leg in legs do
			leg:Destroy()
		end
		-- The world's tube: the server's transform of the track's {x,y,z} spline points.
		local track = table.clone(src)
		track.points = {}
		for i, p in src.points do
			local w = origin * v(p.x, p.y, p.z)
			track.points[i] = { x = w.X, y = w.Y, z = w.Z }
		end
		rings, legs = {}, {}
		local parts, cframes = {}, {}
		local function queue(part: any, cf: any)
			table.insert(parts, part)
			table.insert(cframes, cf)
		end
		-- One leg per checkpoint: its ring, laid at the track's radius and faced down the
		-- spline's tangent there, then guide chords along the spline to the next ring.
		local length = S.length(track)
		local function point(u: number): any
			local q = S.at(track, u)
			return v(q.x, q.y, q.z)
		end
		for k = 1, S.CHECKPOINTS do
			local leg = rbx.Instance.new("Model")
			leg.Name, leg.Parent = `Leg{k}`, field
			legs[k] = leg
			local u0, u1 = (k - 1) / S.CHECKPOINTS, k / S.CHECKPOINTS
			local a = point(u0)
			local base = rbx.CFrame.lookAt(a, point(u0 + 1 / length))
			local body = B.build(rbx)
			B.lay(body, rbx, track.radius)
			B.tint(body, rbx, B.COLORS.far)
			body.model.Parent = leg
			for _, slot in body.parts do
				queue(slot.part, base * slot.offset)
			end
			queue(body.disc, base * tilt)
			rings[k] = body
			local segs = math.max(1, math.ceil(length / S.CHECKPOINTS / RaceCourse.GUIDE_STEP))
			for i = 1, segs do
				local va = point(u0 + (u1 - u0) * (i - 1) / segs)
				local vb = point(u0 + (u1 - u0) * i / segs)
				local seg = rbx.Instance.new("Part")
				seg.Name, seg.Anchored, seg.CanCollide = "Guide", true, false
				seg.Shape = rbx.Enum.PartType.Cylinder
				seg.Size = v((vb - va).Magnitude, track.radius * 0.5, track.radius * 0.5)
				seg.Color, seg.Transparency = rbx.Color3.fromHex(RaceCourse.GUIDE), 0.88
				seg.Parent = leg
				queue(seg, rbx.CFrame.lookAt(va, vb) * tilt)
			end
		end
		workspace:BulkMoveTo(parts, cframes, rbx.Enum.BulkMoveMode.FireCFrameChanged) -- one batch
	end
	-- The lit window rides the sync's next checkpoint; anything else is all-faint.
	local function tintAll(nextCp: number)
		for k, body in rings do
			local lit = nextCp > 0 and k == nextCp
			local after = nextCp > 0 and k == nextCp % S.CHECKPOINTS + 1
			local hex = if lit then B.COLORS.next elseif after then B.COLORS.after else B.COLORS.far
			B.tint(body, rbx, hex)
			body.disc.Transparency = if lit then 0.45 else 0.8
		end
		for k, leg in legs do -- the window: nearby legs only while racing
			leg.Parent = if RaceCourse.shown(k, nextCp, S.CHECKPOINTS) then field else nil
		end
	end
	build(Gen.get(1).id)
	tintAll(0)
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or state.id ~= "race" then
			return
		end
		build(if type(state.track) == "string" then state.track else Gen.get(1).id)
		tintAll(if state.phase == "racing" then state.next or 0 else 0)
	end)
end

return RaceCourse
