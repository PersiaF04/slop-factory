--!strict
-- Atlas (#1756 E0): the Sky Atlas, an endless saga map of minigame levels. Level n is fully
-- determined by (n, seed): its minigame type, difficulty, goal and star bars, so every player
-- and the server agree without storing a level table. Levels come in 15-level episodes on a
-- sawtooth: a ramp over 1-9, a storm spike at 10, breathers at 11-12 (12 is a bonus cloud),
-- a climb to the episode boss at 15, and each episode starts below the last one's peak.
-- Hand-tuned episodes (E1) override generated ones by index; past them this generator runs
-- forever, clamped at CAP so late levels stay readable. Pure: specs drive it.
local Atlas = {}

Atlas.EPISODE = 15
Atlas.CAP = 12 -- the hardest difficulty a generated level reaches
Atlas.STEP = 0.6 -- each episode starts this much above the last one's start
-- The sawtooth within an episode, by position 1-15.
Atlas.SHAPE =
	table.freeze({ 0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 1.4, 0.2, 0, 0.6, 0.9, 1.6 })
Atlas.TYPES = table.freeze({ "rings", "dive", "race", "obby", "gust", "tangle" })
Atlas.BOSS = "defence"
Atlas.REPLAY = 0.25 -- a replay pays this share of a level's base: nothing to farm

export type Goal = { metric: string, better: "high" | "low", target: number, text: string }
export type Level = {
	n: number,
	episode: number,
	pos: number, -- 1-15 within the episode
	kind: "level" | "storm" | "bonus" | "boss",
	type: string, -- a MinigameList id
	difficulty: number,
	seed: number, -- the minigame's own course seed
	goal: Goal,
}

-- Goal makers per type: the metric the minigame reports, which way is better, and the bar.
local GOALS: { [string]: (d: number) -> Goal } = {
	rings = function(d)
		local s = math.max(20, math.floor(60 - 3.5 * d))
		return { metric = "time", better = "low", target = s, text = `Clear every ring in {s}s` }
	end,
	dive = function(d) -- a dive scores at most 1150 (DiveScore): 3 stars stay within reach
		local p = math.min(760, math.floor(450 + 40 * d))
		return { metric = "score", better = "high", target = p, text = `Score {p} on the dive` }
	end,
	race = function(d)
		local s = math.max(25, math.floor(75 - 4 * d))
		return { metric = "time", better = "low", target = s, text = `Finish the race in {s}s` }
	end,
	obby = function(d)
		local s = math.max(30, math.floor(90 - 5 * d))
		return { metric = "time", better = "low", target = s, text = `Reach the chest in {s}s` }
	end,
	gust = function(d)
		local c = math.floor(12 + 3 * d)
		return { metric = "score", better = "high", target = c, text = `Catch {c} falling stars` }
	end,
	tangle = function(d)
		local w = math.min(5, 1 + math.floor(d / 3))
		return { metric = "score", better = "high", target = w, text = `Win {w} duels in a row` }
	end,
	defence = function(d)
		local l = math.min(18, math.floor(6 + d))
		return { metric = "lives", better = "high", target = l, text = `Hold with {l} lives left` }
	end,
}

-- The goal for a minigame type at difficulty d (AtlasEpisodes builds hand-tuned levels with it).
function Atlas.goal(t: string, d: number): Goal
	return GOALS[t](d)
end
-- A small integer hash (xorshift-style over 31 bits): the same everywhere, no Random needed.
local function hash(a: number, b: number): number
	local x = bit32.bxor(a % 2147483647, bit32.lrotate(b % 2147483647, 13))
	x = bit32.bxor(x, bit32.lshift(x, 7))
	x = bit32.bxor(x, bit32.rshift(x, 9))
	x = bit32.bxor(x, bit32.lshift(x, 8))
	return x % 2147483647
end
Atlas.hash = hash

function Atlas.difficulty(n: number): number
	local e, pos = (n - 1) // Atlas.EPISODE, (n - 1) % Atlas.EPISODE + 1
	return math.min(Atlas.CAP, 1 + e * Atlas.STEP + Atlas.SHAPE[pos])
end

-- The minigame for level n: the boss is always Defence; others hash from the seed and never
-- repeat the previous level's type, so the map keeps changing pace.
local function pick(n: number, seed: number): string
	local pos = (n - 1) % Atlas.EPISODE + 1
	if pos == Atlas.EPISODE then
		return Atlas.BOSS
	end
	local types = Atlas.TYPES
	local i = hash(seed, n) % #types + 1
	if n > 1 and types[i] == pick(n - 1, seed) then
		i = i % #types + 1
	end
	return types[i]
end

function Atlas.level(n: number, seed: number): Level
	assert(n >= 1 and n % 1 == 0, "levels count from 1")
	local pos = (n - 1) % Atlas.EPISODE + 1
	local kind: "level" | "storm" | "bonus" | "boss" = "level"
	if pos == Atlas.EPISODE then
		kind = "boss"
	elseif pos == 10 then
		kind = "storm"
	elseif pos == 12 then
		kind = "bonus"
	end
	local d = Atlas.difficulty(n)
	local t = pick(n, seed)
	return {
		n = n,
		episode = (n - 1) // Atlas.EPISODE + 1,
		pos = pos,
		kind = kind,
		type = t,
		difficulty = d,
		seed = hash(seed + 7919, n),
		goal = GOALS[t](d),
	}
end

-- Stars for a result `value` on the level's goal metric: 1 for meeting the bar, 2 and 3 for
-- beating it by a quarter and a half (high) or by 15% and 30% (low).
function Atlas.stars(level: Level, value: number): number
	local g = level.goal
	local bars: { number } = { g.target, g.target * 0.85, g.target * 0.7 }
	if g.better == "high" then
		bars = { g.target, g.target * 1.25, g.target * 1.5 }
	end
	local got = 0
	for i, bar in bars do
		if (g.better == "high" and value >= bar) or (g.better == "low" and value <= bar) then
			got = i
		end
	end
	return got
end

-- A level's base pay: grows 15% an episode and with its place in the episode; bonus clouds
-- and bosses pay double. The caller converts it with the player's own multipliers.
function Atlas.base(level: Level): number
	local m = if level.kind == "bonus" or level.kind == "boss" then 2 else 1
	return math.floor(100 * 1.15 ^ (level.episode - 1) * (1 + 0.05 * level.pos) * m)
end

-- What a finish pays given the best stars already held there: a first clear pays the base
-- plus half per extra star, each newly earned star half the base, and a replay that earns
-- nothing new pays REPLAY of the base. A failed run (0 stars) pays nothing.
function Atlas.reward(level: Level, stars: number, held: number): number
	if stars <= 0 then
		return 0
	end
	local b = Atlas.base(level)
	if held <= 0 then
		return math.floor(b * (1 + 0.5 * (stars - 1)))
	elseif stars > held then
		return math.floor(b * 0.5 * (stars - held))
	end
	return math.floor(b * Atlas.REPLAY)
end

return table.freeze(Atlas)
