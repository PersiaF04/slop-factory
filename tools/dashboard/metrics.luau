--!strict
-- Winners metrics per game from a recorded export (see fixtures/sample.json):
-- D1/D7/D30 retention over cohorts (D30 is the 28-day signal the verdict judges on), average session length, Robux per DAU-day, keep/kill hint,
-- script errors per 1000 DAU-days with a spike flag after the latest release, and plays per
-- platform per promo clip (ClipJoin events, docs/analytics.md).

local Metrics = {}

-- Hint thresholds. Keep: worth more content and ads. Kill: stop investing. Else iterate.
Metrics.KEEP = { d1 = 0.25, d7 = 0.08 }
Metrics.KILL = { d1 = 0.15, d7 = 0.03 }
-- A release spiked errors when its error rate is more than SPIKE times the rate before it.
Metrics.SPIKE = 2

export type Summary = {
	slug: string,
	name: string,
	d1: number?,
	d7: number?,
	d30: number?,
	avgSessionSeconds: number?,
	robuxPerDau: number?,
	hint: string,
	errorRate: number?,
	spikeAfter: string?,
	clips: { ClipPlays },
}

export type ClipPlays = { platform: string, clip: string, plays: number }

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

-- Errors per 1000 DAU over the days that report `errors` and are on or after `from` (and
-- before `to`), as ISO dates that compare as strings.
local function errorRate(days: { any }, from: string?, to: string?): number?
	local errors, dau = 0, 0
	for _, day in days do
		if day.errors ~= nil and (not from or day.date >= from) and (not to or day.date < to) then
			errors += day.errors
			dau += day.dau or 0
		end
	end
	local rate = ratio(errors, dau)
	return rate and rate * 1000
end

-- The overall error rate, and the latest release's version when errors spiked after it.
function Metrics.errors(record: any): (number?, string?)
	local days = record.days or {}
	local latest
	for _, release in record.releases or {} do
		if not latest or release.date > latest.date then
			latest = release
		end
	end
	if not latest then
		return errorRate(days), nil
	end
	local before, after = errorRate(days, nil, latest.date), errorRate(days, latest.date)
	local spiked = before ~= nil and after ~= nil and after > Metrics.SPIKE * before
	return errorRate(days), if spiked then latest.version else nil
end

-- Plays per platform per clip, most first (ties by platform, then clip), merging repeats.
function Metrics.clips(rows: { any }?): { ClipPlays }
	local byKey: { [string]: ClipPlays } = {}
	local out = {}
	for _, row in rows or {} do
		local key = `{row.platform}|{row.clip}`
		local entry = byKey[key]
		if not entry then
			entry = { platform = row.platform, clip = row.clip, plays = 0 }
			byKey[key] = entry
			table.insert(out, entry)
		end
		entry.plays += row.plays or 0
	end
	table.sort(out, function(a, b)
		if a.plays ~= b.plays then
			return a.plays > b.plays
		end
		return if a.platform ~= b.platform then a.platform < b.platform else a.clip < b.clip
	end)
	return out
end

function Metrics.summarize(record: any): Summary
	local robux, dau = 0, 0
	for _, day in record.days or {} do
		robux += day.robux or 0
		dau += day.dau or 0
	end
	local cohorts = record.cohorts or {}
	local d1, d7 = retention(cohorts, "d1"), retention(cohorts, "d7")
	local sessions = record.sessions or { count = 0, seconds = 0 }
	local rate, spike = Metrics.errors(record)
	return {
		slug = record.slug,
		name = record.name,
		d1 = d1,
		d7 = d7,
		d30 = retention(cohorts, "d30"),
		avgSessionSeconds = ratio(sessions.seconds, sessions.count),
		robuxPerDau = ratio(robux, dau),
		hint = Metrics.hint(d1, d7),
		errorRate = rate,
		spikeAfter = spike,
		clips = Metrics.clips(record.clips),
	}
end

return Metrics
