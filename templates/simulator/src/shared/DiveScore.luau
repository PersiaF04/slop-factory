--!strict
-- Kite skydiving scores (#1167): the flare's grade from the height the server saw it at, the
-- landing's payout in Trains, the points a dive scores and the server's short-lived best-dive
-- board. Pure, so specs hold the numbers; the server alone calls grade and payout.
local DiveScore = {}

export type Grade = "perfect" | "good" | "early" | "late"
export type Result = { rings: number, grade: Grade, landed: boolean }
export type Entry = { name: string, score: number, at: number }

DiveScore.TEXT = {
	prompt = "Dive!",
	flare = "Open kite",
	speed = "%d studs/s",
	rings = "Rings %d/%d",
	grade = {
		perfect = "Perfect flare!",
		good = "Good flare",
		early = "Early flare",
		late = "Late flare",
	},
	landed = "On target! +%s %s",
	missed = "Off target · +%s %s",
	board = "Best dives",
	row = "%d. %s · %d",
	again = "Dive again in %ds",
}

-- Points for the board: every ring, the flare and hitting the pad.
DiveScore.POINTS = { ring = 100, perfect = 300, good = 150, early = 0, late = 0, landed = 250 }

-- The flare's grade from the height over the pad the server saw it at; nil never flared.
function DiveScore.grade(spec: any, height: number?): Grade
	local perfect, good = spec.flare.perfect, spec.flare.good
	if height == nil then
		return "late"
	elseif height >= perfect[1] and height <= perfect[2] then
		return "perfect"
	elseif height >= good[1] and height <= good[2] then
		return "good"
	end
	return if height > good[2] then "early" else "late"
end

-- What a dive pays, at `gain` Breeze a Train: `base` plus `ring` per ring, times the grade's
-- multiplier (early pays as late), times `miss` off the pad.
function DiveScore.payout(spec: any, result: Result, gain: number): number
	local pay, mult = spec.pay, spec.pay.mult
	local times = mult[result.grade] or mult.late
	local trains = pay.base + pay.ring * result.rings
	return trains * times * gain * (if result.landed then 1 else pay.miss)
end

function DiveScore.score(result: Result): number
	local p = DiveScore.POINTS
	return result.rings * p.ring + p[result.grade] + (if result.landed then p.landed else 0)
end

-- The board after `entry` (or none) at `now`: entries older than `board.seconds` drop, a name
-- keeps only its best, the best `board.size` stay, highest first and earliest on a tie.
function DiveScore.rank(spec: any, board: { Entry }, entry: Entry?, now: number): { Entry }
	local best: { [string]: Entry } = {}
	local function keep(e: Entry)
		local had = best[e.name]
		if now - e.at <= spec.board.seconds and (not had or e.score > had.score) then
			best[e.name] = e
		end
	end
	for _, e in board do
		keep(e)
	end
	if entry then
		keep(entry)
	end
	local list = {}
	for _, e in best do
		table.insert(list, e)
	end
	table.sort(list, function(a, b)
		return if a.score == b.score then a.at < b.at else a.score > b.score
	end)
	for i = #list, spec.board.size + 1, -1 do
		list[i] = nil
	end
	return list
end

-- What is wrong with a `dive:` block the schema can't see (empty when it is fine).
function DiveScore.validate(spec: any, zones: { string }): { string }
	local errors = {}
	local perfect, good, mult = spec.flare.perfect, spec.flare.good, spec.pay.mult
	if not table.find(zones, spec.from) then
		table.insert(errors, `from: unknown zone {spec.from}`)
	end
	if not (good[1] <= perfect[1] and perfect[1] < perfect[2] and perfect[2] <= good[2]) then
		table.insert(errors, "flare: perfect must sit inside good, low to high")
	end
	if good[2] >= spec.height then
		table.insert(errors, "flare.good: must top out under height")
	end
	if not (mult.perfect >= mult.good and mult.good >= mult.late) then
		table.insert(errors, "pay.mult: perfect >= good >= late")
	end
	local fits = spec.height / spec.fall.dive + good[2] / spec.fall.glide
	if spec.limit < fits then
		table.insert(errors, `limit: a dive needs about {math.ceil(fits)} s`)
	end
	return errors
end

return DiveScore
