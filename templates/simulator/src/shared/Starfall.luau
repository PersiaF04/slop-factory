--!strict
-- Starfall Catch (#1756 S1): the rules of the rebuilt Gust Catch, an on-demand 45 s round in
-- a bowl. Stars fall in patterns (spirals, lines, rings, rain); a golden star only counts
-- caught gliding (high off the ground); a storm shard stuns and breaks the chain. Catches
-- inside the chain window build a multiplier. Pure: the server's round (S2), the HUD (S3)
-- and the specs all read this one table.
local Starfall = {}

-- Seconds a round runs. 45 holds in the 2x bowl: at the same density the nearest of SCALE^2
-- drops is as near as the old bowl's one, so a 16 studs/s runner (default WalkSpeed) keeps the
-- old pace; crossing now takes 10 s, but no pattern asks for it. STARS hold for that reason.
Starfall.ROUND = 45
-- The bowl's linear scale (#1756 upscale): StarfallArena.SCALE, which the spec keeps equal.
-- Drops land over SCALE^2 the area, so a pattern drops SCALE^2 as many in the same time.
Starfall.SCALE = 2
Starfall.RADIUS = 40 * Starfall.SCALE -- studs: the bowl drops land inside
Starfall.FALL = 3 -- seconds from spawn to the ground
Starfall.CHAIN_WINDOW = 2.5 -- seconds between catches that keep a chain alive
Starfall.CHAIN_STEP = 5 -- catches per multiplier step
Starfall.MULT_STEP = 0.5 -- each step adds this
Starfall.MULT_CAP = 4
Starfall.GLIDE = 6 -- studs off the ground a golden star needs
Starfall.STUN = 1 -- seconds a shard stuns
Starfall.MAGNET = table.freeze({ mouse = 0, touch = 2 }) -- extra catch radius on touch, for parity
Starfall.STARS = table.freeze({ 80, 180, 270 }) -- score for 1, 2, 3 stars
Starfall.POINTS = table.freeze({ star = 1, gold = 5, shard = 0 })
Starfall.PATTERNS = table.freeze({ "spiral", "line", "ring", "rain" })
Starfall.GUIDED = table.freeze({ count = 10, every = 1.5, round = 20 }) -- first run: slow stars
Starfall.ENTRY_Z = -38 * Starfall.SCALE -- the bowl spawn's z, shared by the guided lane

export type Kind = "star" | "gold" | "shard"
export type Drop = { kind: Kind, x: number, z: number, at: number }
export type Chain = { chain: number, last: number?, score: number, caught: number, stunned: number? }
-- The HUD's slice of a Sync (S3 draws it): every number is the server's.
export type Hud = {
	score: number,
	caught: number,
	chain: number,
	mult: number,
	left: number,
	stunned: boolean,
}

-- The chain multiplier: 1, then +0.5 every 5 catches, capped at 4.
function Starfall.mult(chain: number): number
	return math.min(Starfall.MULT_CAP, 1 + (chain // Starfall.CHAIN_STEP) * Starfall.MULT_STEP)
end

local rng = require("./Seeded")

-- One pattern's drops, starting at `t0`: 8 to 12 drops per old bowl's area (the same density
-- over the bigger floor), one in eight golden, one in ten a shard. A ring spreads over SCALE
-- times as long so a round's busiest moment fits StarfallView.LIVE. A Sky Atlas level's
-- difficulty (#1756 E3) adds a drop per 2 (per old bowl's area) and shards up to SHARD_CAP.
Starfall.SHARD_CAP = 0.28
function Starfall.pattern(name: string, seed: number, t0: number, level: number?): { Drop }
	local r, drops, area, lv = rng(seed), {}, Starfall.SCALE ^ 2, level or 0
	local n, turn = (8 + math.floor(r() * 5) + lv // 2) * area, r() * math.pi * 2 -- own spin
	local shard = math.min(Starfall.SHARD_CAP, 0.1 + 0.02 * lv)
	for i = 1, n do
		local f = (i - 1) / n
		local x, z
		if name == "spiral" then
			local a, d = turn + f * math.pi * 4, Starfall.RADIUS * (0.2 + 0.7 * f)
			x, z = math.cos(a) * d, math.sin(a) * d
		elseif name == "line" then
			x, z = (f * 2 - 1) * Starfall.RADIUS * 0.8, (r() - 0.5) * 8 * Starfall.SCALE
		elseif name == "ring" then
			local a = turn + f * math.pi * 2
			x, z = math.cos(a) * Starfall.RADIUS * 0.6, math.sin(a) * Starfall.RADIUS * 0.6
		else -- rain
			local a, d = r() * math.pi * 2, math.sqrt(r()) * Starfall.RADIUS * 0.9
			x, z = math.cos(a) * d, math.sin(a) * d
		end
		local roll = r()
		local kind: Kind = if roll < shard
			then "shard"
			elseif roll < shard + 0.125 then "gold"
			else "star"
		table.insert(drops, {
			kind = kind,
			x = x,
			z = z,
			at = t0 + i * (if name == "ring" then 0.1 * Starfall.SCALE else 0.35) / area,
		})
	end
	return drops
end

-- The guided first run: ordinary stars only, slowly crossing from just ahead of the spawn
-- lane toward the bowl's middle. A first-time player walking forward reaches each landing;
-- the old centre-only spiral started 76 studs away and expired before they arrived.
function Starfall.guided(seed: number): { Drop }
	local r, drops = rng(seed + 101), {}
	local drift, kind: Kind = (r() - 0.5) * 4, "star"
	for i = 1, Starfall.GUIDED.count do
		table.insert(drops, {
			kind = kind,
			x = drift + math.sin(i * 1.7) * 7,
			z = Starfall.ENTRY_Z + 13 + (i - 1) * 7,
			at = i * Starfall.GUIDED.every,
		})
	end
	return drops
end
-- A whole round: a pattern every 4 s, cycling through all four in a seeded order; an Atlas
-- level passes its difficulty, which the client draws from too.
function Starfall.round(seed: number, lv: number?): { Drop }
	local r, drops = rng(seed + 7), {}
	local t, k = 1, 0
	while t < Starfall.ROUND - Starfall.FALL do
		k += 1
		local name = Starfall.PATTERNS[(k + math.floor(r() * 4)) % 4 + 1]
		for _, d in Starfall.pattern(name, seed * 31 + k, t, lv) do
			if d.at < Starfall.ROUND - Starfall.FALL then
				table.insert(drops, d)
			end
		end
		t += 4
	end
	return drops
end

-- A catch at `now` (height off the ground for a golden star): the new chain state and the
-- points it scored. A shard stuns and breaks the chain; a stunned player catches nothing.
function Starfall.catch(c: Chain, kind: Kind, now: number, height: number): (Chain, number)
	if c.stunned and now < c.stunned then
		return c, 0
	end
	if kind == "shard" then
		return {
			chain = 0,
			last = nil,
			score = c.score,
			caught = c.caught,
			stunned = now + Starfall.STUN,
		},
			0
	end
	if kind == "gold" and height < Starfall.GLIDE then
		return c, 0 -- a golden star needs a glide
	end
	local alive = c.last ~= nil and now - c.last <= Starfall.CHAIN_WINDOW
	local chain = if alive then c.chain + 1 else 1
	local points = math.floor(Starfall.POINTS[kind] * Starfall.mult(chain) + 0.5)
	return {
		chain = chain,
		last = now,
		score = c.score + points,
		caught = c.caught + 1,
		stunned = nil,
	},
		points
end

return table.freeze(Starfall)
