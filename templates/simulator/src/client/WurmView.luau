--!strict
-- The Mega-Wurm on screen (#1017): each client builds the goofy-eyed sand-wurm locally (a big
-- golden head with googly eyes and glowing blue pupils, a trailing body, four glowing blue rings
-- orbiting its head) and moves it every frame along WurmPath, the same seeded path the server
-- checks ring passes against, so nothing replicates per frame. Shown only while it erupts.
local WurmView = {}

local GOLD, EYE, PUPIL, RING =
	{ 214, 160, 70 }, { 250, 250, 245 }, { 70, 180, 255 }, { 90, 200, 255 }
WurmView.RING_BEADS = 8

export type Deps = {
	rbx: any, -- Instance/Vector3/CFrame/Color3/Enum
	path: any, -- WurmPath
	into: any, -- workspace
	every: number, -- event.wurm.every: the seed is the window index
	rings: number,
	reach: number, -- the ring's radius: a pass within it counts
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
	local beads = {}
	for r = 1, deps.rings do
		beads[r] = {}
		for b = 1, WurmView.RING_BEADS do
			beads[r][b] = ball("Ring", 1.6, RING, true)
		end
	end

	local self = { model = model }
	-- One frame at server time `now`: move every piece, or hide the Wurm when it isn't out.
	function self.step(now: number, out: boolean)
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
		head.CFrame = face
		for _, eye in eyes do -- googly: the pupils wobble in front of the whites
			eye.white.CFrame = face * rbx.CFrame.new(eye.side * 4, 5, -5)
			eye.pupil.CFrame = eye.white.CFrame * rbx.CFrame.new(math.sin(now * 7) * 0.8, 0, -2.4)
		end
		for i, segment in body do
			segment.CFrame = at(path.segment(seed, now, i))
		end
		for r, ring in beads do
			local centre = path.ring(seed, now, r)
			for b, bead in ring do
				local a = b * 2 * math.pi / WurmView.RING_BEADS
				bead.CFrame = at(centre)
					* rbx.CFrame.new(math.cos(a) * deps.reach, math.sin(a) * deps.reach, 0)
			end
		end
	end
	return self
end

return WurmView
