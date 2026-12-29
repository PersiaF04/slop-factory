--!strict
-- Ring Rush's ring bodies (#1756 G3, #1815): the part factory and body pool behind
-- client/RingRushView. The server holds no ring parts — the view draws the course from
-- (seed, difficulty), and each ring's body is built once and pooled: a torus of SEG
-- cylinder segments at its radius plus a faint INNER disc (the perfect target),
-- recoloured per state with tint() and re-sized with lay() so a reused body never gains
-- parts. ui/RingShape owns the layout maths; the lit ring's Neon is its soft rim
-- highlight (FxBudget caps Highlight instances, so the glow rides the material).
--
-- States: next is bright, next+1 dimmer, the rest faint, skipped rings flash red once.
-- PARK is where idle bodies wait, far under the start hoop.
--
--   local pool = B.pool(rbx, parent, bulkMove)
--   local body = pool.get(i, ring.r)   -- a live body (or nil once spent)
--   pool.park(i)                       -- back to the stash, far under the world
--   pool.live()                        -- bodies drawn right now

local RingShape = require("./ui/RingShape")

local RingBodies = {}

RingBodies.SEG = RingShape.SEG -- cylinder segments a ring is drawn from
RingBodies.SEG_LITE = RingShape.SEG_LITE -- the Lite ring's count (budget, #1756)
RingBodies.PARK = { 0, -400, 0 }
RingBodies.LIVE = 20 -- most ring bodies live at once (the whole course)

-- State colours: the bright next ring, the dimmer one after, faint far rings, a skipped
-- ring's one red flash.
RingBodies.COLORS = table.freeze({
	next = "#ffd24a",
	after = "#d8b13c",
	far = "#8c9aa8",
	skip = "#c0392b",
	inner = "#f2e7cf",
})

export type Body = {
	model: any, -- the Model holding everything
	parts: { { part: any, offset: any } }, -- ring parts + their circle offsets
	disc: any, -- the flat INNER disc, brighter on the next ring
	r: number, -- the radius it was last laid for
	seg: number, -- the segment count it was built with
	mesh: any?, -- a torus MeshPart prototype, when the body is one part (#1756 hook)
}

-- One pooled body: `seg` anchored cylinder segments plus the flat disc. `opts.mesh` is a
-- torus MeshPart prototype: once a ring mesh exists the body is that one part instead.
function RingBodies.build(rbx: any, opts: { seg: number?, mesh: any? }?): Body
	local model = rbx.Instance.new("Model")
	model.Name = "Ring"
	local o: { seg: number?, mesh: any? } = opts or {}
	local seg, mesh = o.seg or RingBodies.SEG, o.mesh
	local parts = {}
	if mesh then
		table.insert(parts, { part = mesh:Clone(), offset = nil })
		parts[1].part.Anchored, parts[1].part.CanCollide, parts[1].part.Parent = true, false, model
		seg = 1
	else
		for _ = 1, seg do
			local part = rbx.Instance.new("Part")
			part.Shape = rbx.Enum.PartType.Cylinder
			part.Material = rbx.Enum.Material.SmoothPlastic
			part.Anchored, part.CanCollide, part.Parent = true, false, model
			table.insert(parts, { part = part, offset = nil })
		end
	end
	local disc = rbx.Instance.new("Part")
	disc.Name, disc.Shape = "Inner", rbx.Enum.PartType.Cylinder
	disc.Anchored, disc.CanCollide, disc.Transparency, disc.Parent = true, false, 0.8, model
	disc.Color = rbx.Color3.fromHex(RingBodies.COLORS.inner)
	return { model = model, parts = parts, disc = disc, r = 0, seg = seg, mesh = mesh }
end

-- Re-size a body's circle offsets, part sizes and disc for radius `r` (pool reuse).
function RingBodies.lay(body: Body, rbx: any, r: number)
	body.r = r
	local v, cf, ang = rbx.Vector3.new, rbx.CFrame.new, rbx.CFrame.Angles
	if body.mesh then
		local d, _, t = RingShape.meshSize(r)
		body.parts[1].offset = cf(0, 0, 0)
		body.parts[1].part.Size = v(d, d, t)
	else
		local span, tube = RingShape.span(r, body.seg), RingShape.tube(r)
		for j = 1, body.seg do
			local x, y, roll = RingShape.seat(r, body.seg, j)
			body.parts[j].offset = cf(x, y, 0) * ang(0, 0, roll)
			body.parts[j].part.Size = v(span, tube, tube)
		end
	end
	body.disc.Size = v(0.15, r * 2, r * 2)
end

-- Recolour a body's ring parts for its state (the disc keeps its own faint look). `lit`
-- is the next ring: its segments go Neon, the soft rim highlight FxBudget allows (no
-- Highlight instances outside FxPool). `trans` fades the segments — only the next gate
-- reads solid, so the scaled rings don't stack into a wall (#1902 R15).
function RingBodies.tint(body: Body, rbx: any, hex: string, lit: boolean?, trans: number?)
	local color = rbx.Color3.fromHex(hex)
	local material = if lit then rbx.Enum.Material.Neon else rbx.Enum.Material.SmoothPlastic
	for _, slot in body.parts do
		slot.part.Color, slot.part.Material = color, material
		slot.part.Transparency = trans or 0
	end
end

-- The body pool: at most LIVE models exist, parked ones are reused. Parking moves a
-- body's parts to PARK in one bulkMove batch. `seg` is the rings' segment count
-- (RingShape.seg on Lite).
function RingBodies.pool(rbx: any, parent: any, bulkMove: any, live: number?, seg: number?)
	local park = rbx.CFrame.new(table.unpack(RingBodies.PARK))
	local drawn, free, made = {}, {}, 0
	local cap = live or RingBodies.LIVE
	local api = {}

	function api.get(i: number, r: number): Body?
		if drawn[i] then
			return drawn[i]
		end
		if made - #free >= cap then
			return nil -- the pool's spent
		end
		local body = table.remove(free) or RingBodies.build(rbx, { seg = seg })
		if body.model.Parent == nil then
			body.model.Parent = parent
			made += 1
		end
		RingBodies.lay(body, rbx, r)
		drawn[i] = body
		return body
	end

	function api.park(i: number)
		local body = drawn[i]
		if not body then
			return
		end
		local parts, cframes = {}, {}
		for _, slot in body.parts do
			table.insert(parts, slot.part)
			table.insert(cframes, park)
		end
		table.insert(parts, body.disc)
		table.insert(cframes, park)
		bulkMove(parts, cframes)
		body.disc.Transparency = 0.8
		drawn[i] = nil
		table.insert(free, body)
	end

	function api.parkAll()
		for i in drawn do
			api.park(i)
		end
	end

	function api.live(): number
		local n = 0
		for _ in drawn do
			n += 1
		end
		return n
	end

	function api.at(i: number): Body?
		return drawn[i]
	end

	return api
end

return RingBodies
