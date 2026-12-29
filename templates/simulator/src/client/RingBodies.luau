--!strict
-- Ring Rush's ring bodies (#1756 G3, #1815): the part factory and body pool behind
-- client/RingRushView. The server holds no ring parts — the view draws the course from
-- (seed, difficulty), and each ring's body is built once and pooled: a ring of SEG small
-- parts at its radius plus a faint INNER disc (the perfect target), recoloured per state
-- with tint() and re-sized with lay() so a reused body never gains parts.
--
-- States: next is bright, next+1 dimmer, the rest faint, skipped rings flash red once.
-- PARK is where idle bodies wait, far under the start hoop.
--
--   local pool = B.pool(rbx, parent, bulkMove)
--   local body = pool.get(i, ring.r)   -- a live body (or nil once spent)
--   pool.park(i)                       -- back to the stash, far under the world
--   pool.live()                        -- bodies drawn right now

local RingBodies = {}

RingBodies.SEG = 16 -- small parts a ring is drawn from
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
}

-- One pooled body: SEG anchored parts plus the flat disc.
function RingBodies.build(rbx: any): Body
	local model = rbx.Instance.new("Model")
	model.Name = "Ring"
	local parts = {}
	for _ = 1, RingBodies.SEG do
		local part = rbx.Instance.new("Part")
		part.Anchored, part.CanCollide, part.Parent = true, false, model
		table.insert(parts, { part = part, offset = nil })
	end
	local disc = rbx.Instance.new("Part")
	disc.Name, disc.Shape = "Inner", rbx.Enum.PartType.Cylinder
	disc.Anchored, disc.CanCollide, disc.Transparency, disc.Parent = true, false, 0.8, model
	disc.Color = rbx.Color3.fromHex(RingBodies.COLORS.inner)
	return { model = model, parts = parts, disc = disc, r = 0 }
end

-- Re-size a body's circle offsets, part sizes and disc for radius `r` (pool reuse).
function RingBodies.lay(body: Body, rbx: any, r: number)
	body.r = r
	local seg = RingBodies.SEG
	for j = 1, seg do
		local a = (j - 1) * (2 * math.pi / seg)
		body.parts[j].offset = rbx.CFrame.new(math.cos(a) * r, math.sin(a) * r, 0)
		body.parts[j].part.Size = rbx.Vector3.new(r * 0.5, r * 0.22, r * 0.22)
	end
	body.disc.Size = rbx.Vector3.new(0.15, r * 2, r * 2)
end

-- Recolour a body's ring parts for its state; `trans` fades the slabs too, so
-- only the next gate reads solid (the disc keeps its own faint look).
function RingBodies.tint(body: Body, rbx: any, hex: string, trans: number?)
	for _, slot in body.parts do
		slot.part.Color = rbx.Color3.fromHex(hex)
		slot.part.Transparency = trans or 0
	end
end

-- The body pool: at most LIVE models exist, parked ones are reused. Parking moves a
-- body's parts to PARK in one bulkMove batch.
function RingBodies.pool(rbx: any, parent: any, bulkMove: any, live: number?)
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
		local body = table.remove(free) or RingBodies.build(rbx)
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
