--!strict
-- Nightly kill / iterate / keep verdict per game, the rule in docs/research/2026-12-growth.md
-- (actions A14, A41); thresholds.json holds the numbers. Under `minCohort` first plays nothing
-- is judged (iterate). Kill: D1 under kill.d1. Keep: D1 at keep.d1 and a median session of
-- keep.sessionMinutes; anything between is iterate. Every reason names its cohort, the
-- denominator of each rate.

export type Thresholds = {
	minCohort: number,
	kill: { d1: number },
	keep: { d1: number, sessionMinutes: number },
}

-- session: the median session in minutes.
export type Metrics = { cohort: number?, d1: number?, d7: number?, session: number? }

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
	return "keep", `D1 {pct(d1)} and median session {session} min {of}`
end

return Verdict
