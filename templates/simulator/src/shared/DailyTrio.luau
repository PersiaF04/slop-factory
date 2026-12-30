--!strict
-- DailyTrio (#888): three minigame challenges a UTC day, a three-rung reward ladder and
-- tomorrow's three on show (the "come back tomorrow" hook). Picks are seeded by the day from the
-- pool the server passes (the minigames this place runs), so every server agrees. The save holds
-- data.trio = { day, got = { n, n, n }, claimed }, made on first touch and reset by the day, so
-- older saves need no migration (as EventQuests). Pure: the server records runs and pays claims;
-- client/ui/TrioCard draws `view`.
local Atlas = require("./Atlas")

local DailyTrio = { DAY = 86400 }

-- Slot k's goal: play its game n times, or one run that earns a star or wins (a race has no stars).
DailyTrio.GOALS = table.freeze({
	table.freeze({ kind = "play", n = 1 }),
	table.freeze({ kind = "play", n = 2 }),
	table.freeze({ kind = "star", n = 1 }),
})
-- Rung k pays once k slots are done, claimed in order: the third is the big one.
DailyTrio.LADDER = table.freeze({
	table.freeze({ currency = "Gems", amount = 5 }),
	table.freeze({ currency = "Gems", amount = 10 }),
	table.freeze({ currency = "Gems", amount = 25 }),
})
-- stylua: ignore
DailyTrio.TEXT = table.freeze({
	title = "Daily Trio", play = "Play %d×", star = "1 star or a win", claim = "Claim",
	rung = "%d done", tomorrow = "Tomorrow: %s", done = "Trio complete! Back tomorrow",
	reset = "New trio in %s", got = "%d/%d", check = "Done", reward = "+%d %s",
})

-- "07:04:09" to the reset, hours first (the card's countdown).
function DailyTrio.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d:%02d", s // 3600, s % 3600 // 60, s % 60)
end

export type Row = { id: string, kind: string, n: number, got: number, done: boolean }
export type View = {
	day: number,
	rows: { Row },
	claimed: number,
	ready: boolean,
	nextAt: number,
	tomorrow: { string },
}

function DailyTrio.day(now: number): number
	return math.floor(now / DailyTrio.DAY)
end

-- Up to three distinct games from `pool` for `day`, the same on every server and client.
function DailyTrio.picks(day: number, pool: { string }): { string }
	local left, out = table.clone(pool), {}
	for k = 1, math.min(3, #left) do
		table.insert(out, table.remove(left, Atlas.hash(day, 4241 + k) % #left + 1) :: string)
	end
	return out
end

local function slate(data: any, day: number): any
	local s = data.trio
	if type(s) ~= "table" or s.day ~= day then
		s = { day = day, got = { 0, 0, 0 }, claimed = 0 }
		data.trio = s
	end
	return s
end

-- One finished run ({ id, stars, outcome }, a MinigameStats result) moves today's slots of its
-- game. True when a slot moved, so the server only re-syncs on change.
function DailyTrio.record(data: any, pool: { string }, run: any, now: number): boolean
	local day = DailyTrio.day(now)
	local s, moved = slate(data, day), false
	local starred = (tonumber(run.stars) or 0) >= 1 or run.outcome == "win"
	for k, id in DailyTrio.picks(day, pool) do
		local goal = DailyTrio.GOALS[k]
		if id == run.id and (goal.kind == "play" or starred) and s.got[k] < goal.n then
			s.got[k] += 1
			moved = true
		end
	end
	return moved
end

-- Slots done today.
function DailyTrio.done(data: any, pool: { string }, now: number): number
	local s, n = slate(data, DailyTrio.day(now)), 0
	for k in DailyTrio.picks(s.day, pool) do
		n += if s.got[k] >= DailyTrio.GOALS[k].n then 1 else 0
	end
	return n
end

-- Claims the next rung when enough slots are done: its number and reward, or nil.
function DailyTrio.claim(data: any, pool: { string }, now: number): (number?, any)
	local rung = slate(data, DailyTrio.day(now)).claimed + 1
	if rung > DailyTrio.done(data, pool, now) then
		return nil, nil
	end
	data.trio.claimed = rung
	return rung, DailyTrio.LADDER[rung]
end

-- What TrioSync sends: today's rows, rungs claimed, whether one waits, the UTC reset and the
-- three games tomorrow brings.
function DailyTrio.view(data: any, pool: { string }, now: number): View
	local day = DailyTrio.day(now)
	local s, rows = slate(data, day), {}
	for k, id in DailyTrio.picks(day, pool) do
		local goal = DailyTrio.GOALS[k]
		table.insert(
			rows,
			{ id = id, kind = goal.kind, n = goal.n, got = s.got[k], done = s.got[k] >= goal.n }
		)
	end
	return {
		day = day,
		rows = rows,
		claimed = s.claimed,
		ready = DailyTrio.done(data, pool, now) > s.claimed,
		nextAt = (day + 1) * DailyTrio.DAY,
		tomorrow = DailyTrio.picks(day + 1, pool),
	}
end

return table.freeze(DailyTrio)
