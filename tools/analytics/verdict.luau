--!strict
-- Nightly kill / iterate / keep / scale verdict per game, the rule in
-- docs/research/2026-12-growth.md (actions A14, A34, A41, A51); thresholds.json holds the numbers.
-- Under `minCohort` first plays nothing is judged (iterate). Kill: D1 under kill.d1. Keep: D1 at
-- keep.d1 and a median session of keep.sessionMinutes; anything between is iterate. Scale: a keep
-- whose D7 reaches scale.d7, whose 28-day curve (the API's D30) holds d30OfD7 of D7, with bounce
-- before 180 s under maxBounce and the median session in sessionBand. Every reason names its
-- cohort, the denominator of each rate.

export type Thresholds = {
	minCohort: number,
	kill: { d1: number },
	keep: { d1: number, sessionMinutes: number },
	scale: { d7: number, d30OfD7: number, maxBounce: number, sessionBand: { number } },
}

-- session: median minutes; bounce: share of first plays that left before 180 s.
export type Metrics = {
	cohort: number?,
	d1: number?,
	d7: number?,
	d30: number?,
	session: number?,
	bounce: number?,
}

local Verdict = {}

function Verdict.validate(t: any): Thresholds
	assert(type(t) == "table", "thresholds must be an object")
	assert(type(t.minCohort) == "number" and t.minCohort > 0, "minCohort must be > 0")
	for _, field in { "kill", "keep" } do
		local v = type(t[field]) == "table" and t[field].d1
		assert(type(v) == "number" and v >= 0 and v <= 1, `{field}.d1 must be in 0..1`)
	end
	local minutes = t.keep.sessionMinutes
	assert(type(minutes) == "number" and minutes > 0, "keep.sessionMinutes must be > 0")
	local scale = t.scale
	assert(type(scale) == "table", "scale must be an object")
	for _, key in { "d7", "d30OfD7", "maxBounce" } do
		local v = scale[key]
		assert(type(v) == "number" and v >= 0 and v <= 1, `scale.{key} must be in 0..1`)
	end
	local band = scale.sessionBand
	assert(
		type(band) == "table"
			and type(band[1]) == "number"
			and type(band[2]) == "number"
			and band[1] < band[2],
		"scale.sessionBand must be [low, high]"
	)
	assert(t.kill.d1 <= t.keep.d1, "kill thresholds must not exceed keep thresholds")
	return t
end

local function pct(value: number): string
	return string.format("%.1f%%", value * 100)
end

-- Returns the verdict and a reason citing the cohort (the denominator of every rate).
function Verdict.decide(m: Metrics, t: Thresholds): (string, string)
	local cohort = m.cohort
	if cohort == nil or cohort < t.minCohort then
		return "iterate", `{cohort or 0} first plays, under {t.minCohort}: not judged yet`
	end
	local of = `of {cohort} first plays`
	local d1, session = m.d1, m.session
	if d1 == nil then
		return "iterate", `no D1 for the {cohort} first plays`
	elseif d1 < t.kill.d1 then
		return "kill", `D1 {pct(d1)} {of}, under {pct(t.kill.d1)}`
	elseif d1 < t.keep.d1 then
		return "iterate", `D1 {pct(d1)} {of}, under {pct(t.keep.d1)}`
	elseif session == nil or session < t.keep.sessionMinutes then
		local seen = if session then `{session} min` else "no data"
		return "iterate", `median session {seen} {of}, under {t.keep.sessionMinutes} min`
	end
	local keep = `D1 {pct(d1)} and median session {session} min {of}`
	local s, d7, d30, bounce = t.scale, m.d7, m.d30, m.bounce
	if d7 == nil or d7 < s.d7 then
		return "keep", `{keep}; D7 {if d7 then pct(d7) else "unknown"}, under {pct(s.d7)}`
	elseif d30 == nil or d30 < d7 * s.d30OfD7 then
		local seen = if d30 then pct(d30) else "unknown"
		return "keep", `{keep}; D30 {seen} collapsing from D7 {pct(d7)}`
	elseif bounce == nil or bounce >= s.maxBounce then
		local seen = if bounce then pct(bounce) else "unknown"
		return "keep", `{keep}; {seen} left before 180 s, not under {pct(s.maxBounce)}`
	elseif session < s.sessionBand[1] or session > s.sessionBand[2] then
		return "keep", `{keep}; outside the {s.sessionBand[1]}-{s.sessionBand[2]} min band`
	end
	return "scale", `{keep}; D7 {pct(d7)}, D30 {pct(d30)}, {pct(bounce)} bounced before 180 s`
end

return Verdict
