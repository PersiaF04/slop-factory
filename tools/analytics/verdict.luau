--!strict
-- Nightly verdict per game (growth research rec 12, docs/research/actions.md A14). Thresholds
-- live in thresholds.json; nothing is judged below `minCohort` first plays (watch).
-- Kill: D1 or D7 below `kill`. Scale: D1 and D7 at `scale` and D30 (the 28-day signal) at
-- `scale.d30`. Keep: D1 and D7 at `keep`. Anything between kill and keep: iterate.

export type Thresholds = {
	minCohort: number,
	scale: { d1: number, d7: number, d30: number },
	keep: { d1: number, d7: number },
	kill: { d1: number, d7: number },
}

export type Metrics = { cohort: number?, d1: number?, d7: number?, d30: number? }

local Verdict = {}

function Verdict.validate(thresholds: any): Thresholds
	assert(type(thresholds) == "table", "thresholds must be an object")
	assert(
		type(thresholds.minCohort) == "number" and thresholds.minCohort > 0,
		"minCohort must be > 0"
	)
	for _, band in { "scale", "keep", "kill" } do
		local rates = thresholds[band]
		assert(type(rates) == "table", `{band} must be an object`)
		for _, day in if band == "scale" then { "d1", "d7", "d30" } else { "d1", "d7" } do
			local rate = rates[day]
			assert(
				type(rate) == "number" and rate >= 0 and rate <= 1,
				`{band}.{day} must be in 0..1`
			)
		end
	end
	assert(
		thresholds.kill.d1 <= thresholds.keep.d1 and thresholds.kill.d7 <= thresholds.keep.d7,
		"kill thresholds must not exceed keep thresholds"
	)
	assert(
		thresholds.keep.d1 <= thresholds.scale.d1 and thresholds.keep.d7 <= thresholds.scale.d7,
		"keep thresholds must not exceed scale thresholds"
	)
	return thresholds
end

local function pct(rate: number?): string
	return if rate then string.format("%.1f%%", rate * 100) else "n/a"
end

-- The verdict and why, citing the cohort and every rate it was judged on.
function Verdict.explain(metrics: Metrics, thresholds: Thresholds): (string, string)
	local cohort, d1, d7, d30 = metrics.cohort, metrics.d1, metrics.d7, metrics.d30
	local seen = `D1 {pct(d1)}, D7 {pct(d7)}, D30 {pct(d30)} on {cohort or 0} players`
	if cohort == nil or d1 == nil or d7 == nil or cohort < thresholds.minCohort then
		return "watch", `{seen}; needs {thresholds.minCohort} players with D1 and D7`
	elseif d1 < thresholds.kill.d1 or d7 < thresholds.kill.d7 then
		return "kill",
			`{seen}; below kill D1 {pct(thresholds.kill.d1)} or D7 {pct(thresholds.kill.d7)}`
	end
	local scale = thresholds.scale
	if d1 >= scale.d1 and d7 >= scale.d7 and d30 ~= nil and d30 >= scale.d30 then
		return "scale",
			`{seen}; at scale D1 {pct(scale.d1)}, D7 {pct(scale.d7)}, D30 {pct(scale.d30)}`
	elseif d1 >= thresholds.keep.d1 and d7 >= thresholds.keep.d7 then
		return "keep", `{seen}; at keep D1 {pct(thresholds.keep.d1)}, D7 {pct(thresholds.keep.d7)}`
	end
	return "iterate", `{seen}; between kill and keep`
end

function Verdict.decide(metrics: Metrics, thresholds: Thresholds): string
	return (Verdict.explain(metrics, thresholds))
end

return Verdict
