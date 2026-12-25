--!strict
-- Nightly keep / watch / kill verdict per game. Thresholds live in thresholds.json.
-- Keep: D1 and D7 at or above `keep` on a cohort of at least `minCohort` players.
-- Kill: the same cohort size, and D1 or D7 below `kill`. Anything else, or too few players: watch.

export type Thresholds = {
	minCohort: number,
	keep: { d1: number, d7: number },
	kill: { d1: number, d7: number },
}

export type Metrics = { cohort: number?, d1: number?, d7: number? }

local Verdict = {}

function Verdict.validate(thresholds: any): Thresholds
	assert(type(thresholds) == "table", "thresholds must be an object")
	assert(
		type(thresholds.minCohort) == "number" and thresholds.minCohort > 0,
		"minCohort must be > 0"
	)
	for _, band in { "keep", "kill" } do
		local rates = thresholds[band]
		assert(type(rates) == "table", `{band} must be an object`)
		for _, day in { "d1", "d7" } do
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
	return thresholds
end

function Verdict.decide(metrics: Metrics, thresholds: Thresholds): string
	local cohort, d1, d7 = metrics.cohort, metrics.d1, metrics.d7
	if cohort == nil or d1 == nil or d7 == nil or cohort < thresholds.minCohort then
		return "watch"
	elseif d1 >= thresholds.keep.d1 and d7 >= thresholds.keep.d7 then
		return "keep"
	elseif d1 < thresholds.kill.d1 or d7 < thresholds.kill.d7 then
		return "kill"
	end
	return "watch"
end

return Verdict
