--!strict
-- The Mega-Wurm on screen (#1017): each client builds the goofy-eyed sand-wurm locally (a big
-- golden head with googly eyes and glowing blue pupils, a trailing body, four glowing blue rings
-- orbiting its head) and moves it every frame along WurmPath, the same seeded path the server
-- checks ring passes against, so nothing replicates per frame. Shown only while it erupts.
local WurmView = {}

local GOLD, EYE, PUPIL, RING =
	{ 214, 160, 70 }, { 250, 250, 245 }, { 70, 180, 255 }, { 90, 200, 255 }
-- Each ring is a hoop of glowing beads (#1164: the old 8 faint dots were undiscoverable) that
-- pulses while motion is on, and the one nearest you carries the single Highlight.
WurmView.RING_BEADS = 16
WurmView.BEAD = 2.4 -- studs across; the pulse swells it by up to PULSE
WurmView.PULSE = 0.3
WurmView.FLINCH = 0.35 -- seconds the head jerks back after a hit

export type Deps = {
	rbx: any, -- Instance/Vector3/CFrame/Color3/Enum
	path: any, -- WurmPath
	into: any, -- workspace
	every: number, -- event.wurm.every: the seed is the window index
	rings: number,
	reach: number, -- the ring's radius: a pass within it counts
	lively: (() -> boolean)?, -- Motion.enabled in play: false under reduced motion, no pulse
	highlight: (() -> any?)?, -- FxPool lease("highlight") in play
}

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
	local head = ball("Head", 16, GOLD, false)
	local eyes = {}
	for side = -1, 1, 2 do
		table.insert(eyes, {
			white = ball("Eye", 6, EYE, false),
			pupil = ball("Pupil", 2.6, PUPIL, true),
			side = side,
		})
	end
	local body = {}
	for i = 1, path.SEGMENTS do
		table.insert(body, ball("Segment", 15 - i * 0.6, GOLD, false))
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
	local nearestHoop, flinchUntil = hoops[1], -math.huge
	local self = { model = model, hoops = hoops, glow = glow, head = head }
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
		local h = path.head(seed, now)
		local ahead = path.head(seed, now + 0.1)
		local face = rbx.CFrame.lookAt(v(h.X, h.Y, h.Z), v(ahead.X, ahead.Y, ahead.Z))
		if now < flinchUntil and deps.lively and deps.lively() then
			face *= rbx.CFrame.Angles(math.sin((flinchUntil - now) * 40) * 0.25, 0, 0)
		end
		head.CFrame = face
		for _, eye in eyes do -- googly: the pupils wobble in front of the whites
			eye.white.CFrame = face * rbx.CFrame.new(eye.side * 4, 5, -5)
			eye.pupil.CFrame = eye.white.CFrame * rbx.CFrame.new(math.sin(now * 7) * 0.8, 0, -2.4)
		end
		for i, segment in body do
			segment.CFrame = at(path.segment(seed, now, i))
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
