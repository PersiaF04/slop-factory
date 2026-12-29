--!strict
-- Kite Dive courses (#1756 V1): the one fixed drop becomes a skill game. Five drop sites (one
-- per early zone, a new one every SITE_EVERY dive levels), a "Dive of the Day" seeded by date,
-- gold thread rings off the main line, ring values that grow with depth and with speed (tuck
-- to arrive fast: later rings pay more), a target island that drifts, and a bullseye landing.
-- Rings sit where Skydive.path puts them; this module adds what a course scores. Pure.
local rng = require("./Seeded")

local DiveCourse = {}

DiveCourse.SITES = 5
DiveCourse.SITE_EVERY = 3 -- dive levels per new site
DiveCourse.DAY = 86400
DiveCourse.RING = 100 -- a main ring's base points; ×(1 + depth) down the course
DiveCourse.GOLD = 3 -- a gold thread ring's multiple of a main ring
DiveCourse.FAST = 1.5 -- ×points for a ring taken at tuck speed
DiveCourse.COMBO_STEP = 0.25 -- each unbroken ring adds this to the multiplier
DiveCourse.RISE = 200 -- studs each site further out drops higher (#1756: was 120 over 500)
-- the island's sway, studs and seconds, and the bullseye's studs from its centre: x1.75 with
-- the pad's radius (#1756 upscale: 12 and 3 over a 12-stud pad)
DiveCourse.DRIFT = { amp = 21, period = 9 }
DiveCourse.BULLSEYE = 5
DiveCourse.LANDING = { bullseye = 2, on = 1.25, miss = 0.5 } -- ×the dive's points
DiveCourse.STARS = { 0.45, 0.7 } -- 2 and 3 stars: shares of the course's best possible score

export type Site = { zone: string, height: number, unlock: number }

-- The drop sites for the game's zones (in Config order): the first SITES zones, higher drops
-- further out (from `base` studs), each unlocked at its dive level.
function DiveCourse.sites(zones: { string }, base: number): { Site }
	local out = {}
	for i = 1, math.min(DiveCourse.SITES, #zones) do
		out[i] = {
			zone = zones[i],
			height = base + DiveCourse.RISE * (i - 1),
			unlock = 1 + DiveCourse.SITE_EVERY * (i - 1),
		}
	end
	return out
end

-- The sites a dive level has opened.
function DiveCourse.open(sites: { Site }, level: number): { Site }
	local out = {}
	for _, site in sites do
		if level >= site.unlock then
			table.insert(out, site)
		end
	end
	return out
end

-- Today's seed for site `i`: the same for every server all day, new at midnight UTC.
function DiveCourse.daily(now: number, i: number): number
	return (now // DiveCourse.DAY) * 101 + i
end

-- Which main rings have a gold thread ring beside them (about one in three, never the last),
-- and its sideways offset in studs.
function DiveCourse.golds(seed: number, rings: number): { [number]: number }
	local r, out = rng(seed), {}
	for i = 1, rings - 1 do
		if r() < 0.34 then
			out[i] = (if r() < 0.5 then -1 else 1) * (18 + r() * 10)
		end
	end
	return out
end

-- Points for ring `i` of `n` taken in a run whose combo is `combo` rings long.
function DiveCourse.points(
	i: number,
	n: number,
	gold: boolean,
	fast: boolean,
	combo: number
): number
	local base = DiveCourse.RING * (1 + i / n) * (if gold then DiveCourse.GOLD else 1)
	return math.floor(
		base * (if fast then DiveCourse.FAST else 1) * (1 + DiveCourse.COMBO_STEP * combo)
	)
end

-- The island's sideways drift at `t` seconds into the dive (its phase from the seed).
function DiveCourse.drift(seed: number, t: number): number
	local phase = (seed % 97) / 97 * 2 * math.pi
	return DiveCourse.DRIFT.amp * math.sin(2 * math.pi * t / DiveCourse.DRIFT.period + phase)
end

-- The landing, by studs from the island's centre and the pad's radius.
function DiveCourse.landing(dist: number, radius: number): string
	return if dist <= DiveCourse.BULLSEYE then "bullseye" elseif dist <= radius then "on" else "miss"
end

-- The best a course allows (every ring and gold, fast, unbroken, a bullseye): the stars' scale.
function DiveCourse.best(n: number, golds: { [number]: number }): number
	local total, combo = 0, 0
	for i = 1, n do
		total += DiveCourse.points(i, n, false, true, combo)
		combo += 1
		if golds[i] then
			total += DiveCourse.points(i, n, true, true, combo)
			combo += 1
		end
	end
	return math.floor(total * DiveCourse.LANDING.bullseye)
end

function DiveCourse.stars(score: number, best: number): number
	local share = score / best
	return if share >= DiveCourse.STARS[2] then 3 elseif share >= DiveCourse.STARS[1] then 2 else 1
end

return table.freeze(DiveCourse)
