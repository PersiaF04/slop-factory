--!strict
-- Winners metrics per game from a recorded export (see fixtures/sample.json):
-- D1/D7 retention over cohorts, average session length, Robux per DAU-day, keep/kill hint.

local Metrics = {}

-- Hint thresholds. Keep: worth more content and ads. Kill: stop investing. Else iterate.
Metrics.KEEP = { d1 = 0.25, d7 = 0.08 }
Metrics.KILL = { d1 = 0.15, d7 = 0.03 }

export type Summary = {
	slug: string,
	name: string,
	d1: number?,
	d7: number?,
	avgSessionSeconds: number?,
	robuxPerDau: number?,
	hint: string,
}

local function ratio(numerator: number, denominator: number): number?
	return if denominator > 0 then numerator / denominator else nil
end

local function retention(cohorts: { any }, day: string): number?
	local returned, size = 0, 0
	for _, cohort in cohorts do
		if cohort[day] ~= nil then
			returned += cohort[day]
			size += cohort.size
		end
	end
	return ratio(returned, size)
end

function Metrics.hint(d1: number?, d7: number?): string
	if d1 == nil or d7 == nil then
		return "need data"
	elseif d1 < Metrics.KILL.d1 or d7 < Metrics.KILL.d7 then
		return "kill"
	elseif d1 >= Metrics.KEEP.d1 and d7 >= Metrics.KEEP.d7 then
		return "keep"
	end
	return "iterate"
end

function Metrics.summarize(record: any): Summary
	local robux, dau = 0, 0
	for _, day in record.days or {} do
		robux += day.robux or 0
		dau += day.dau or 0
	end
	local d1, d7 = retention(record.cohorts or {}, "d1"), retention(record.cohorts or {}, "d7")
	local sessions = record.sessions or { count = 0, seconds = 0 }
	return {
		slug = record.slug,
		name = record.name,
		d1 = d1,
		d7 = d7,
		avgSessionSeconds = ratio(sessions.seconds, sessions.count),
		robuxPerDau = ratio(robux, dau),
		hint = Metrics.hint(d1, d7),
	}
end

return Metrics
