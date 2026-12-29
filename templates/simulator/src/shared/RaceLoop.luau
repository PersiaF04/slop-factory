--!strict
-- RaceLoop (#1756 R2, #1862): one race round's pure core — Progress on the tube, ring
-- passes filling the meter, drafting seconds, boost spends, placement by ahead. Pure.
local RaceLoop = {}

local function dsq(a: any, b: any): number
	return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2
end

function RaceLoop.new(S: any, track: any)
	local racers: { [any]: any } = {}
	local order: { any } = {}
	local placed = 0
	local api = {}

	local function scalar(r: any): number -- progress for "who's ahead": laps then checkpoint
		return (r.run.lap - 1) * S.CHECKPOINTS + r.run.next
	end

	-- A racer (a RaceBot for `bot`) starts lap 1 at checkpoint 1 with an empty meter.
	function api.join(id: any, bot: any?): any
		local r = {
			id = id,
			run = { lap = 1, next = 1 },
			meter = 0,
			draft = 0, -- seconds currently close behind a rival
			boostUntil = -1,
			rings = 0,
			bot = bot,
		}
		racers[id] = r
		table.insert(order, r)
		return r
	end

	function api.racer(id: any): any
		return racers[id]
	end

	-- The whole field for the client sync (#1902 R12): name + progress per racer,
	-- `self` marks the recipient. Bots carry their exact spline `u`, so remote
	-- clients can draw every glider — rigs, minimap dots — without position
	-- replication; remote players are found by name and ride their own root.
	function api.field(forName: string?): { any }
		local list = {}
		for _, r in order do
			local name = if r.bot then r.bot.name elseif r.id and r.id.Name then r.id.Name else "?"
			list[#list + 1] = {
				name = name,
				self = name == forName,
				bot = r.bot ~= nil,
				u = if r.bot then r.bot.u else nil,
				next = r.run.next,
				lap = r.run.lap,
				place = r.place,
			}
		end
		return list
	end

	-- A sampled position for `id`: tries the next checkpoint; a pass ticks the meter
	-- a RING_FILL and returns "ring", a crossing of the line on the last lap "finish".
	function api.pass(id: any, pos: any): string?
		local r = racers[id]
		if not r or r.place then
			return nil
		end
		r.pos = pos
		if not S.pass(track, r.run, r.run.next, pos) then
			return nil
		end
		r.rings += 1
		r.meter = S.fill(r.meter, 1, 0)
		return if S.finished(r.run) then "finish" else "ring"
	end

	-- Every tick: a racer within DRAFT_REACH of a rival ahead of them is drafting —
	-- the seconds count for the SLIPSTREAM chip and drip DRAFT_FILL into the meter.
	function api.draft(dt: number)
		for _, r in order do
			if r.place then
				continue
			end
			local close = false
			for _, q in order do
				if
					q ~= r
					and r.pos
					and q.pos
					and scalar(q) > scalar(r)
					and dsq(r.pos, q.pos) < S.DRAFT_REACH ^ 2
				then
					close = true
					break
				end
			end
			r.draft = if close then r.draft + dt else 0
			if close then
				r.meter = S.fill(r.meter, 0, dt)
			end
		end
	end

	-- A BOOST intent: spends through RaceTrack.boost; the burst lasts BOOST.seconds.
	function api.boost(id: any, now: number): boolean
		local r = racers[id]
		if not r or r.place then
			return false
		end
		local ok, meter = S.boost(r.meter)
		if ok then
			r.meter, r.boostUntil = meter, now + S.BOOST.seconds
		end
		return ok
	end

	-- The racer's speed multiplier for the glide: boost and the slipstream bonus.
	function api.mult(id: any, now: number): number
		local r = racers[id]
		return if r then S.speed(now < r.boostUntil, r.draft) else 1
	end

	-- Place for `id`: finishers take the next place in order, the rest rank by
	-- RaceTrack.ahead — tied on (lap, next), the bounded pos nearer the shared
	-- gate wins, so place tracks where a racer actually is (#1902 R11).
	function api.place(id: any): number
		local r = racers[id]
		if not r then
			return 0
		end
		if S.finished(r.run) and not r.place then
			placed += 1
			r.place = placed
		end
		if r.place then
			return r.place
		end
		local ahead = 0
		for _, q in order do
			local qFirst = q.place ~= nil or (q ~= r and S.ahead(q.run, r.run))
			if not qFirst and q ~= r and not S.ahead(r.run, q.run) and r.pos and q.pos then
				local g = S.ring(track, r.run.next)
				qFirst = dsq(q.pos, g) < dsq(r.pos, g)
			end
			if qFirst then
				ahead += 1
			end
		end
		return ahead + 1
	end

	function api.drop(id: any)
		local r = racers[id]
		if r then
			racers[id] = nil
			table.remove(order, table.find(order, r) or #order + 1)
		end
	end

	return api
end

return table.freeze(RaceLoop)
