--!strict
-- MinigameStats (#1756 C3): what a save remembers about each minigame, and the one place a
-- finished run is scored into it. data.minigames[id] = { best, stars, plays, wins, xp, level,
-- week, weekBest }: best is the all-time high, stars the most ever earned, week the ISO-ish
-- week index (Monday 00:00 UTC) weekBest belongs to, so the weekly board resets by itself.
-- record() returns the MinigameSession.Result fields the result card shows. Pure: specs drive it.
local MinigameSession = require("./MinigameSession")

local MinigameStats = {}

MinigameStats.MAX_LEVEL = 50
MinigameStats.XP = { play = 10, star = 10, win = 5, best = 15 }
MinigameStats.WEEK = 7 * 24 * 3600
MinigameStats.EPOCH = 4 * 24 * 3600 -- 1970-01-05, the first Monday: weeks start Monday UTC

export type Entry = {
	best: number,
	stars: number,
	plays: number,
	wins: number,
	xp: number,
	level: number,
	week: number,
	weekBest: number,
}

function MinigameStats.week(now: number): number
	return (now - MinigameStats.EPOCH) // MinigameStats.WEEK
end

-- The level for `xp`: level n needs 25·(n−1)² xp, so early levels come fast and late ones slow.
function MinigameStats.level(xp: number): number
	return math.min(MinigameStats.MAX_LEVEL, math.floor(math.sqrt(math.max(0, xp) / 25)) + 1)
end

-- xp still needed for the next level and that level's span, for the result card's bar.
function MinigameStats.progress(xp: number): (number, number)
	local lv = MinigameStats.level(xp)
	if lv >= MinigameStats.MAX_LEVEL then
		return 0, 1
	end
	local from, to = 25 * (lv - 1) ^ 2, 25 * lv ^ 2
	return to - xp, to - from
end

-- This save's entry for `id`, made empty on first touch.
function MinigameStats.entry(data: any, id: string): Entry
	data.minigames = data.minigames or {}
	local e = data.minigames[id]
	if not e then
		e = { best = 0, stars = 0, plays = 0, wins = 0, xp = 0, level = 1, week = -1, weekBest = 0 }
		data.minigames[id] = e
	end
	return e
end

-- Scores one finished run into the save. `run` = { id, score, outcome, spec? } where spec
-- carries the star thresholds. Returns the Result (rewards and rank are the caller's).
function MinigameStats.record(data: any, run: any, now: number): MinigameSession.Result
	local e = MinigameStats.entry(data, run.id)
	local score = math.max(0, tonumber(run.score) or 0)
	local stars = MinigameSession.stars(run.spec, score)
	local newBest = score > e.best
	local thisWeek = MinigameStats.week(now)
	if e.week ~= thisWeek then
		e.week, e.weekBest = thisWeek, 0
	end
	local x = MinigameStats.XP
	local gained = x.play
		+ x.star * stars
		+ (if run.outcome == "win" then x.win else 0)
		+ (if newBest and e.plays > 0 then x.best else 0)
	e.plays += 1
	e.wins += if run.outcome == "win" then 1 else 0
	e.best = math.max(e.best, score)
	e.weekBest = math.max(e.weekBest, score)
	e.stars = math.max(e.stars, stars)
	e.xp += gained
	e.level = MinigameStats.level(e.xp)
	return {
		id = run.id,
		outcome = run.outcome or "done",
		score = score,
		stars = stars,
		best = e.best,
		newBest = newBest,
		rewards = {},
		xp = gained,
		level = e.level,
		rank = nil,
	}
end

return table.freeze(MinigameStats)
