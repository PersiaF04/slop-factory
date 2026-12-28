--!strict
-- Tangle Duels, rebuilt (#1756 T1): opt-in best-of-3 timing duels. A player taps another's
-- kite to invite; the duel starts only when they accept (the old proximity tangle dragged
-- anyone in). Each round a marker sweeps a bar; tap it inside the centre zone. Rounds get
-- faster, the zone narrower, and from round 2 the marker wobbles. A perfect (the zone's inner
-- core) stuns the rival's next round. The rank is Elo-lite: Paper, Silk, Storm. No stakes.
-- Pure: the server (T2), the duel bar (T3) and specs share it.
local TangleMatch = {}

TangleMatch.INVITE_TTL = 10 -- seconds an invite waits for its answer
TangleMatch.SNOOZE = 30 -- seconds a declined pair can't re-invite
TangleMatch.WINS = 2 -- best of 3
TangleMatch.WINDOW = 4 -- seconds to tap each round (no tap is a miss)
TangleMatch.STUN = 0.4 -- seconds a perfect freezes the rival's next marker
TangleMatch.ROUND = { -- per round: seconds a sweep takes, zone half-width (of 1), wobble
	{ period = 1.4, zone = 0.18, wobble = 0 },
	{ period = 1.1, zone = 0.13, wobble = 0.12 },
	{ period = 0.85, zone = 0.09, wobble = 0.2 },
}
TangleMatch.CORE = 0.3 -- the perfect core, as a share of the zone
TangleMatch.RATING = 1000 -- a new duellist's rating
TangleMatch.K = 32
TangleMatch.TIERS =
	{ { name = "Paper", at = 0 }, { name = "Silk", at = 1100 }, { name = "Storm", at = 1300 } }

export type Tap = { kind: string, pos: number } -- kind: perfect | hit | miss
export type Match = {
	a: number,
	b: number,
	round: number,
	wins: { [number]: number },
	stun: { [number]: boolean },
}

-- Invites: `invites[to] = { from, at }`, `snooze["a:b"] = until`. Returns ok and a reason.
function TangleMatch.invite(
	invites: any,
	snooze: any,
	from: number,
	to: number,
	now: number
): (boolean, string?)
	if from == to then
		return false, "self"
	elseif (snooze[`{from}:{to}`] or 0) > now then
		return false, "snoozed"
	elseif invites[to] and now - invites[to].at < TangleMatch.INVITE_TTL then
		return false, "busy"
	end
	invites[to] = { from = from, at = now }
	return true, nil
end

-- `to` answers the invite from `from`: a Match on yes, nil (and a snooze) on no or a stale one.
function TangleMatch.answer(
	invites: any,
	snooze: any,
	to: number,
	from: number,
	yes: boolean,
	now: number
): Match?
	local inv = invites[to]
	invites[to] = nil
	if not (inv and inv.from == from and now - inv.at < TangleMatch.INVITE_TTL) then
		return nil
	elseif not yes then
		snooze[`{from}:{to}`] = now + TangleMatch.SNOOZE
		return nil
	end
	return { a = from, b = to, round = 1, wins = { [from] = 0, [to] = 0 }, stun = {} }
end

-- The marker in -1..1 at `t` seconds into round `r`; `seed` sets the wobble's phase.
function TangleMatch.marker(r: number, t: number, seed: number): number
	local p = TangleMatch.ROUND[math.clamp(r, 1, 3)]
	local sweep = math.sin(2 * math.pi * t / p.period)
	return math.clamp(sweep + p.wobble * math.sin(2 * math.pi * t * 2.7 / p.period + seed), -1, 1)
end

-- A tap at marker position `pos` in round `r`.
function TangleMatch.judge(r: number, pos: number): Tap
	local zone = TangleMatch.ROUND[math.clamp(r, 1, 3)].zone
	local off = math.abs(pos)
	local kind = if off <= zone * TangleMatch.CORE
		then "perfect"
		elseif off <= zone then "hit"
		else "miss"
	return { kind = kind, pos = pos }
end

local RANK = { perfect = 3, hit = 2, miss = 1 }

-- Round `r` with both taps (nil = no tap, a miss): the winner's id, or nil for a replay.
function TangleMatch.round(m: Match, ta: Tap?, tb: Tap?): number?
	local a: Tap, b: Tap = ta or { kind = "miss", pos = 1 }, tb or { kind = "miss", pos = 1 }
	local ra, rb = RANK[a.kind], RANK[b.kind]
	local winner = if ra ~= rb
		then (if ra > rb then m.a else m.b)
		elseif a.kind == "miss" or math.abs(a.pos) == math.abs(b.pos) then nil
		else (if math.abs(a.pos) < math.abs(b.pos) then m.a else m.b)
	m.stun = { [m.b] = a.kind == "perfect" or nil, [m.a] = b.kind == "perfect" or nil } :: any
	if winner then
		m.wins[winner] += 1
		m.round += 1
	end
	return winner
end

-- The match winner once someone has WINS rounds, else nil.
function TangleMatch.winner(m: Match): number?
	return if m.wins[m.a] >= TangleMatch.WINS
		then m.a
		elseif m.wins[m.b] >= TangleMatch.WINS then m.b
		else nil
end

-- Rating change for a player rated `mine` who beat (won = true) or lost to `theirs`.
function TangleMatch.delta(mine: number, theirs: number, won: boolean): number
	local expected = 1 / (1 + 10 ^ ((theirs - mine) / 400))
	return math.floor(TangleMatch.K * ((if won then 1 else 0) - expected) + 0.5)
end

function TangleMatch.tier(rating: number): string
	local name = TangleMatch.TIERS[1].name
	for _, tier in TangleMatch.TIERS do
		name = if rating >= tier.at then tier.name else name
	end
	return name
end

return table.freeze(TangleMatch)
