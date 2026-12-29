--!strict
-- RaceCourse (#1756 R2, #1862): the tube the world was missing — client-drawn like Ring
-- Rush (the server holds no ring parts). CHECKPOINTS big rings stand on the track's
-- closed spline, built once off the pad's CFrame (the same transform RaceFly flies),
-- with faint guide cylinders between them. The next checkpoint ring lights bright, the
-- one after dimmer, the rest faint — `next` rides the race sync, so every racer sees
-- their own. The course stays dressed faint between rounds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaceCourse = {}

RaceCourse.GUIDE = "#8fd3ff" -- the faint sky tube between rings

function RaceCourse.mount(env: any, remotes: any, pad: BasePart, B: any)
	local rbx = env.rbx
	local Sim = ReplicatedStorage.Simulator
	local S = require(Sim.RaceTrack)
	local RaceTracks = require(Sim.RaceTracks)
	local RaceMeshes = require(Sim.RaceMeshes)
	-- B = client/RingBodies (injected: specs can't evaluate script.Parent)
	local v = rbx.Vector3.new
	-- The world's tube: the server's transform of the track's {x,y,z} spline points.
	local track = table.clone(RaceTracks[1])
	track.points = {}
	-- RaceTrack.origin: the one transform the server, the flyer and this share (#1902).
	local origin = S.origin(pad, rbx.CFrame)
	for i, p in RaceTracks[1].points do
		local w = origin * v(p.x, p.y, p.z)
		track.points[i] = { x = w.X, y = w.Y, z = w.Z }
	end
	local field = rbx.Instance.new("Folder")
	field.Name, field.Parent = "RaceCourse", workspace
	-- The disc and guide cylinders' axis is X; tilt turns it onto the ring normal (Z).
	local tilt = rbx.CFrame.Angles(0, math.pi / 2, 0)
	local rings, parts, cframes = {}, {}, {}
	local function queue(part: any, cf: any)
		table.insert(parts, part)
		table.insert(cframes, cf)
	end
	-- The Blender torus (#1756): RingBodies takes a `mesh` prototype once the stub's
	-- MeshId is uploaded; until then (or absent the store) the rings stay cylinders.
	local store = ReplicatedStorage:FindFirstChild("RaceMeshes")
	local ringMesh = store and RaceMeshes.ready(store:FindFirstChild("CheckpointRing"))
	-- The rings: one pooled-style body per checkpoint, set off the centreline by
	-- S.ring's spread (#1902 R9) and faced down the spline to the next checkpoint.
	-- Lite drops to the small ring.
	local ringSeg = if env.motion.lite() then B.SEG_LITE else B.SEG
	for k = 1, S.CHECKPOINTS do
		local a = S.ring(track, k)
		local b = S.checkpoint(track, k % S.CHECKPOINTS + 1)
		local base = rbx.CFrame.lookAt(v(a.x, a.y, a.z), v(b.x, b.y, b.z))
		local body = B.build(rbx, { seg = ringSeg, mesh = ringMesh })
		B.lay(body, rbx, track.radius * S.RING_SCALE) -- drawn gate == capture radius (#1902 R12)
		B.tint(body, rbx, B.COLORS.far)
		body.model.Parent = field
		for _, slot in body.parts do
			queue(slot.part, base * slot.offset)
		end
		queue(body.disc, base * tilt)
		rings[k] = body
	end
	-- The faint guide tube: thin cylinders halfway between checkpoint samples, so the
	-- line of the loop reads between the gates.
	local segs = S.CHECKPOINTS * 2
	for i = 1, segs do
		local a, b = S.at(track, (i - 1) / segs), S.at(track, i / segs)
		local va, vb = v(a.x, a.y, a.z), v(b.x, b.y, b.z)
		local seg = rbx.Instance.new("Part")
		seg.Name, seg.Anchored, seg.CanCollide = "Guide", true, false
		seg.Shape = rbx.Enum.PartType.Cylinder
		seg.Size = v((vb - va).Magnitude, track.radius * 0.5, track.radius * 0.5)
		seg.Color, seg.Transparency = rbx.Color3.fromHex(RaceCourse.GUIDE), 0.88
		seg.Parent = field
		queue(seg, rbx.CFrame.lookAt(va, vb) * tilt)
	end
	workspace:BulkMoveTo(parts, cframes, rbx.Enum.BulkMoveMode.FireCFrameChanged) -- one batch
	-- The lit window rides the sync's next checkpoint; anything else is all-faint.
	-- Only the next gate reads solid — the rest go pale and 0.6 translucent, so
	-- the scaled rings don't stack into a wall of grey on screen (#1902 R15).
	local function tintAll(nextCp: number)
		for k, body in rings do
			local lit = nextCp > 0 and k == nextCp
			local after = nextCp > 0 and k == nextCp % S.CHECKPOINTS + 1
			local hex = if lit then B.COLORS.next elseif after then B.COLORS.after else B.COLORS.far
			B.tint(body, rbx, hex, lit, if lit then 0 else 0.6) -- lit goes Neon; rest fade
			body.disc.Transparency = if lit then 0.45 else 0.8
		end
	end
	tintAll(0)
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or state.id ~= "race" then
			return
		end
		tintAll(if state.phase == "racing" then state.next or 0 else 0)
	end)
end

return RaceCourse
