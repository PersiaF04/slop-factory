--!strict
-- The Mega-Wurm on screen (#1017): each client builds the goofy-eyed sand-wurm locally (a big
-- golden head with googly eyes and glowing blue pupils, a trailing body, four glowing blue rings
-- orbiting its head) and moves it every frame along WurmPath, the same seeded path the server
-- checks ring passes against, so nothing replicates per frame. Shown only while it erupts; a
-- sand ripple marks where it will breach next.
-- A game with its own Wurm meshes (games/<slug>/assets/WurmMeshes: Head, Segment) gets the
-- armoured sandstone head and plated body rings instead of the balls (#1164).
local WurmView = {}

local GOLD, EYE, PUPIL, RING =
	{ 214, 160, 70 }, { 250, 250, 245 }, { 70, 180, 255 }, { 90, 200, 255 }
-- Each ring is a hoop of glowing beads (#1164: the old 8 faint dots were undiscoverable) that
-- pulses while motion is on, and the one nearest you carries the single Highlight.
WurmView.RING_BEADS = 16
WurmView.BEAD = 2.4 -- studs across; the pulse swells it by up to PULSE
WurmView.PULSE = 0.3
WurmView.FLINCH = 0.35 -- seconds the head jerks back after a hit
WurmView.RIPPLE = 36 -- studs across the sand ripple grows to just before a breach

export type Deps = {
	rbx: any, -- Instance/Vector3/CFrame/Color3/Enum
	path: any, -- WurmPath
	into: any, -- workspace
	every: number, -- event.wurm.every: the seed is the window index
	rings: number,
	reach: number, -- the ring's radius: a pass within it counts
	lively: (() -> boolean)?, -- Motion.enabled in play: false under reduced motion, no pulse
	highlight: (() -> any?)?, -- FxPool lease("highlight") in play
	models: any?, -- ReplicatedStorage.WurmMeshes (Head, Segment models) or nil: the balls
}

-- The meshed body ring's barrel runs along X; a quarter turn lays it along the path.
local SEGMENT_TURN = math.pi / 2

function WurmView.new(deps: Deps)
	local rbx, path = deps.rbx, deps.path
	local v = rbx.Vector3.new
	local model = rbx.Instance.new("Model")
	model.Name = "MegaWurm"
	local function ball(name: string, d: number, rgb: { number }, neon: boolean): any
		local p = rbx.Instance.new("Part")
		p.Name, p.Shape, p.Size = name, rbx.Enum.PartType.Ball, v(d, d, d)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		p.Material = if neon then rbx.Enum.Material.Neon else rbx.Enum.Material.Sand
		p.Parent = model
		return p
	end
	local headMesh = deps.models and deps.models:FindFirstChild("Head")
	local ringMesh = deps.models and deps.models:FindFirstChild("Segment")
	local plates = headMesh and headMesh:FindFirstChild("Plates")
	local ringPart = ringMesh and ringMesh:FindFirstChildWhichIsA("BasePart")
	local meshed = plates ~= nil and ringPart ~= nil
	local turn = rbx.CFrame.Angles(0, SEGMENT_TURN, 0)
	local head, eyes, extras, body = nil :: any, {}, {}, {}
	if meshed then
		-- The meshed head ("Head", so hits and the spec still find it) carries its own eyes;
		-- its other pieces (the mouth) keep their offset from the plates.
		head = plates:Clone()
		head.Name, head.Parent = "Head", model
		for _, piece in headMesh:GetChildren() do
			if piece ~= plates and piece:IsA("BasePart") then
				local part = piece:Clone()
				part.Parent = model
				table.insert(
					extras,
					{ part = part, offset = plates.CFrame:ToObjectSpace(piece.CFrame) }
				)
			end
		end
		for i = 1, path.SEGMENTS do
			local ring = ringPart:Clone()
			ring.Name, ring.Size = "Segment", ringPart.Size * ((15 - i * 0.6) / 15)
			ring.Parent = model
			table.insert(body, ring)
		end
	else
		head = ball("Head", 16, GOLD, false)
		for side = -1, 1, 2 do
			table.insert(eyes, {
				white = ball("Eye", 6, EYE, false),
				pupil = ball("Pupil", 2.6, PUPIL, true),
				side = side,
			})
		end
		for i = 1, path.SEGMENTS do
			table.insert(body, ball("Segment", 15 - i * 0.6, GOLD, false))
		end
	end
	local beads, hoops = {}, {}
	for r = 1, deps.rings do
		beads[r] = {}
		local hoop = rbx.Instance.new("Model")
		hoop.Name, hoop.Parent = `Hoop{r}`, model
		hoops[r] = hoop
		for b = 1, WurmView.RING_BEADS do
			local bead = ball("Ring", WurmView.BEAD, RING, true)
			bead.Parent, beads[r][b] = hoop, bead
		end
	end
	-- The next ring to fly through: one Highlight leased from FxPool (none over its budget).
	local glow: any = if deps.highlight then deps.highlight() else nil
	if glow then
		glow.Name, glow.FillTransparency, glow.OutlineTransparency = "NextRing", 0.6, 0
		glow.FillColor = rbx.Color3.fromRGB(RING[1], RING[2], RING[3])
		glow.OutlineColor = rbx.Color3.fromRGB(255, 255, 255)
		glow.Adornee, glow.Parent = hoops[1], model
	end

	-- A hit (#1164): the ring nearest you bursts and the head flinches (no flinch under reduced
	-- motion). The caller emits through FxPool.particles, which owns the budget and the gate.
	local spark = rbx.Instance.new("ParticleEmitter")
	spark.Name, spark.Enabled, spark.Rate = "Burst", false, 0
	spark.Color = rbx.ColorSequence.new(rbx.Color3.fromRGB(RING[1], RING[2], RING[3]))
	spark.LightEmission, spark.Speed = 1, rbx.NumberRange.new(12, 24)
	spark.Lifetime, spark.SpreadAngle = rbx.NumberRange.new(0.4, 0.8), rbx.Vector2.new(180, 180)
	spark.Size = rbx.NumberSequence.new(1.2, 0)
	-- The telegraph (#1164): a sand ripple on the spot it will breach, widening to RIPPLE
	-- studs across as the moment nears; gone once the head is out.
	local ripple = rbx.Instance.new("Part")
	ripple.Name, ripple.Shape = "Ripple", rbx.Enum.PartType.Cylinder
	ripple.Anchored, ripple.CanCollide, ripple.CanQuery, ripple.CanTouch = true, false, false, false
	ripple.Color, ripple.Material =
		rbx.Color3.fromRGB(GOLD[1], GOLD[2], GOLD[3]), rbx.Enum.Material.Sand
	ripple.Transparency = 0.25
	local nearestHoop, flinchUntil = hoops[1], -math.huge
	local self = { model = model, hoops = hoops, glow = glow, head = head, ripple = ripple }
	function self.burst(now: number): any
		flinchUntil = now + WurmView.FLINCH
		spark.Parent = nearestHoop and nearestHoop:FindFirstChild("Ring") or head
		return spark
	end
	-- One frame at server time `now`: move every piece, or hide the Wurm when it isn't out.
	-- `focus` (your root's position) picks the ring the Highlight marks.
	function self.step(now: number, out: boolean, focus: any?)
		model.Parent = if out then deps.into else nil
		if not out then
			return
		end
		local seed = math.floor(now) // deps.every
		local function at(p: any): any
			return rbx.CFrame.new(p.X, p.Y, p.Z)
		end
		local lurk = path.ripple(seed, now)
		ripple.Parent = if lurk then model else nil
		if lurk then -- a flat disc: the cylinder's axis turned upright
			local d = WurmView.RIPPLE * (0.3 + 0.7 * lurk.t)
			ripple.Size = v(0.6, d, d)
			ripple.CFrame = rbx.CFrame.new(lurk.X, lurk.Y + 0.3, lurk.Z)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		local h = path.head(seed, now)
		local ahead = path.head(seed, now + 0.1)
		local face = rbx.CFrame.lookAt(v(h.X, h.Y, h.Z), v(ahead.X, ahead.Y, ahead.Z))
		if now < flinchUntil and deps.lively and deps.lively() then
			face *= rbx.CFrame.Angles(math.sin((flinchUntil - now) * 40) * 0.25, 0, 0)
		end
		head.CFrame = face
		for _, extra in extras do
			extra.part.CFrame = face * extra.offset
		end
		for _, eye in eyes do -- googly: the pupils wobble in front of the whites
			eye.white.CFrame = face * rbx.CFrame.new(eye.side * 4, 5, -5)
			eye.pupil.CFrame = eye.white.CFrame * rbx.CFrame.new(math.sin(now * 7) * 0.8, 0, -2.4)
		end
		local lead = h -- each ring faces the piece in front of it, so the body bends along the path
		for i, segment in body do
			local p = path.segment(seed, now, i)
			segment.CFrame = if meshed
				then rbx.CFrame.lookAt(v(p.X, p.Y, p.Z), v(lead.X, lead.Y, lead.Z)) * turn
				else at(p)
			lead = p
		end
		local swell = if deps.lively and deps.lively()
			then 1 + WurmView.PULSE * (0.5 + 0.5 * math.sin(now * 4))
			else 1
		local nearest = math.huge
		for r, ring in beads do
			local centre = path.ring(seed, now, r)
			local away = if focus then path.distance(focus, centre) else math.huge
			if away < nearest then
				nearest, nearestHoop = away, hoops[r]
				if glow then
					glow.Adornee = hoops[r]
				end
			end
			for b, bead in ring do
				bead.Size = v(1, 1, 1) * WurmView.BEAD * swell
				local a = b * 2 * math.pi / WurmView.RING_BEADS
				bead.CFrame = at(centre)
					* rbx.CFrame.new(math.cos(a) * deps.reach, math.sin(a) * deps.reach, 0)
			end
		end
	end
	return self
end

return WurmView
