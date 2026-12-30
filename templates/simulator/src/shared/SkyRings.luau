--!strict
-- Sky Rings (#852 lane D): every `every` seconds a trail of `count` rings opens in the sky for
-- `open` seconds. Steering the kite through them in order pays a Breeze shower, and a full trail
-- may also hatch a rare critter. Both sides compute the schedule and ring spots from the server
-- clock and a per-server seed, like Gust, so no per-frame remote is needed. The server judges a
-- pass by its own clock and the kite's distance to the ring; the client only says which ring.

local SkyRings = {}

export type Spec = {
	every: number, -- seconds between trails
	open: number, -- seconds a trail stays up; under `every`, so trails never overlap
	count: number, -- rings in a trail
	radius: number, -- studs from a ring's centre that still counts as through it
	pay: number, -- Breeze per ring, in Trains at the player's current gain
	full: number, -- multiplier on the shower for passing every ring
	rare: number, -- 0..1: the chance a full trail also hatches a rare critter
}
export type State = { trail: number, passed: number, paid: number? }
export type Ring = { x: number, y: number, z: number }

-- What is wrong with a `rings:` block the schema can't see (empty when it is fine).
function SkyRings.validate(spec: Spec): { string }
	if spec.open >= spec.every then
		return { "open: must be under every, so two trails never overlap" }
	end
	return {}
end

-- The trail open at `now`, or nil between trails.
function SkyRings.trail(spec: Spec, now: number): number?
	local n = math.floor(now / spec.every)
	return if now - n * spec.every < spec.open then n else nil
end

-- Where ring `i` of trail `n` sits, each axis in -1..1, the same on every machine. x runs along
-- the trail in order; y wanders and z snakes (#1756: a sine of 1.5 bends from a per-trail phase,
-- plus a little wander) so each trail is a new path without zigzagging across the sky.
function SkyRings.ring(spec: Spec, n: number, i: number, seed: number): Ring
	local function wander(salt: number): number
		return ((n * 7919 + i * 104729 + seed * salt) % 997) / 498 - 1
	end
	local along = if spec.count > 1 then (i - 1) / (spec.count - 1) * 2 - 1 else 0
	local phase = ((n * 7919 + seed * 89) % 997) / 997 * 2 * math.pi
	local snake = 0.8 * math.sin(phase + along * 1.5 * math.pi) + 0.2 * wander(53)
	return { x = along, y = wander(31), z = snake }
end

-- The sky the trails fly in, shared so the client draws rings where the server judges them.
-- #1756 upscale: 228 x 120 studs (was 120 x 60, 3.8x the area). The pad is 18 west of the plaza's
-- middle; `ahead` moves the box's middle east so its west end stays where it was (78 west of the
-- plaza's middle, clear of the hub) and its east end is the first zone pad's far edge (World:
-- plaza 60 + walkway 40 + pad 80), where the floor starts climbing to the next zone.
SkyRings.SKY = {
	lift = 9, -- studs above the anchor (the train pad): kite height (PlayerKites flies 2-10 up)
	ahead = 54, -- studs east (+x) of the anchor the box is centred on
	span = { x = 114, y = 3, z = 60 }, -- half-size of the box the rings wander in
	reach = 34, -- how far a kite flies from its player (PlayerKites: up to about 33, #1170)
}
SkyRings.PRACTICE_SCALE = 1.25 -- guided pass radius: same course, gentler judgment

-- Ring `i` of trail `n` in world studs above `anchor`.
function SkyRings.spot(spec: Spec, anchor: Ring, n: number, i: number, seed: number): Ring
	local r, s = SkyRings.ring(spec, n, i, seed), SkyRings.SKY.span
	return {
		x = anchor.x + SkyRings.SKY.ahead + r.x * s.x,
		y = anchor.y + SkyRings.SKY.lift + r.y * s.y,
		z = anchor.z + r.z * s.z,
	}
end

-- Judges a pass through ring `i` at the server's `now`, `distance` studs from its centre. Rings
-- go in order and each counts once; a new trail starts the count again. Returns ok and why not.
function SkyRings.pass(
	spec: Spec,
	state: State,
	now: number,
	i: number,
	distance: number
): (boolean, string?)
	local n = SkyRings.trail(spec, now)
	if n == nil then
		return false, "no trail is open"
	elseif n ~= state.trail then
		state.trail, state.passed, state.paid = n, 0, nil
	end
	if state.paid == n then
		return false, "this trail has paid"
	elseif i ~= state.passed + 1 then
		return false, `ring {state.passed + 1} is next`
	elseif distance > spec.radius then
		return false, "missed the ring"
	end
	state.passed = i
	return true, nil
end

-- The client's side of a run: the ring the kite at `kite` just flew through, to send as PassRing,
-- or nil. `run` remembers the trail and the next ring, so each ring is sent once, in order.
export type Run = { trail: number, next: number }
function SkyRings.flyBy(
	spec: Spec,
	run: Run,
	n: number,
	kite: any, -- a Ring table in specs, a Vector3 from the client
	anchor: Ring,
	seed: number,
	wide: any? -- a guided run's pass radius reads wider, as the server judges it
): number?
	if run.trail ~= n then
		run.trail, run.next = n, 1
	end
	if run.next > spec.count then
		return nil
	end
	local spot = SkyRings.spot(spec, anchor, n, run.next, seed)
	local radius = spec.radius * (if wide then SkyRings.PRACTICE_SCALE else 1)
	local x, y, z = kite.X or kite.x, kite.Y or kite.y, kite.Z or kite.z
	local dx, dy, dz = x - spot.x, y - spot.y, z - spot.z
	if dx * dx + dy * dy + dz * dz > radius * radius then
		return nil
	end
	run.next += 1
	return run.next - 1
end

-- The trail's shower, paid once: `gain` Breeze (one Train) per ring passed, times `full` when
-- every ring was, and a rare critter when `roll` (0-1) lands under `rare` on a full trail.
function SkyRings.settle(spec: Spec, state: State, gain: number, roll: number): (number, boolean)
	if state.paid == state.trail or state.passed == 0 then
		return 0, false
	end
	state.paid = state.trail
	local whole = state.passed >= spec.count
	local breeze = state.passed * spec.pay * gain * (if whole then spec.full else 1)
	return breeze, whole and roll < spec.rare
end

-- The rare critter a full trail hatches: one of zone `zoneId`'s collectibles above the commonest
-- rarity, chosen by `pick` (0-1), or nil when the zone has none.
function SkyRings.critter(config: any, zoneId: string, pick: number): string?
	local rarities, ids = config.collection.rarities, {}
	for _, critter in config.collection.collectibles do
		local zone = critter.zone or config.zones[1].id
		local gift = (critter :: any).exclusive -- a gift-only critter never drops here (#888)
		if zone == zoneId and critter.rarity ~= rarities[1].name and not gift then
			table.insert(ids, critter.id)
		end
	end
	return ids[math.floor(pick * #ids) + 1]
end

return SkyRings
