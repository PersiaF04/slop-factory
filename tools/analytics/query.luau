--!strict
-- Analytics Query API (beta) client: one universe's D1/D7/D30, ARPDAU, ARPPU, DAU, the
-- ScriptError custom-event count and the session band counts (docs/analytics.md) for a day.
-- `http` is injected so specs replay fixtures/query-response.json. The key only travels as
-- the x-api-key header. The beta's path and metric names are kept here, in one place, so a
-- change to the API is a change to this file.
local Analytics = require("../../packages/framework/src/Analytics")

local Query = {}

Query.ENDPOINT = "https://apis.roblox.com/analytics-query-gateway/v1/universes/%s/metrics:query"
Query.METRICS = {
	d1 = "D1Retention",
	d7 = "D7Retention",
	d30 = "D30Retention",
	arpdau = "ARPDAU",
	arppu = "ARPPU",
	dau = "DailyActiveUsers",
	errors = "CustomEvent.ScriptError",
}
for _, band in Analytics.SESSION_BANDS do
	Query.METRICS[band.name] = `CustomEvent.{band.name}`
end

export type Result = {
	cohort: number?,
	d1: number?,
	d7: number?,
	d30: number?,
	arpdau: number?,
	arppu: number?,
	dau: number?,
	errors: number?,
	bounce: number?,
	session: number?,
}
export type Http = (request: any) -> { ok: boolean, status: number, body: any }

function Query.request(universeId: string, date: string, key: string): any
	local names = {}
	for _, name in Query.METRICS do
		table.insert(names, name)
	end
	table.sort(names)
	return {
		url = string.format(Query.ENDPOINT, universeId),
		method = "POST",
		headers = { ["x-api-key"] = key, ["Content-Type"] = "application/json" },
		body = { date = date, metrics = names },
	}
end

-- Maps the response rows to our fields. The cohort is the smaller of the D1 and D7 cohorts,
-- so the verdict never judges on more players than both rates saw.
function Query.parse(body: any): Result
	assert(type(body) == "table" and type(body.metrics) == "table", "response has no metrics list")
	local byName = {}
	for _, row in body.metrics do
		byName[row.name] = row
	end
	local result: any = {}
	for field, name in Query.METRICS do
		local row = byName[name]
		result[field] = if row and type(row.value) == "number" then row.value else nil
	end
	result.bounce, result.session = Query.sessions(result)
	for _, band in Analytics.SESSION_BANDS do
		result[band.name] = nil
	end
	local d1, d7 = byName[Query.METRICS.d1], byName[Query.METRICS.d7]
	if d1 and d7 and d1.cohortSize and d7.cohortSize then
		result.cohort = math.min(d1.cohortSize, d7.cohortSize)
	end
	return result
end

-- From the session band counts: the share that ended before 180 s, and the median session
-- in minutes as the midpoint of the band holding it (25 for the open top band). Nil when
-- no band was counted.
function Query.sessions(counts: { [string]: any }): (number?, number?)
	local total = 0
	for _, band in Analytics.SESSION_BANDS do
		total += counts[band.name] or 0
	end
	if total <= 0 then
		return nil, nil
	end
	local seen, from = 0, 0
	for _, band in Analytics.SESSION_BANDS do
		seen += counts[band.name] or 0
		if seen >= total / 2 then
			local upTo = if band.upTo == math.huge then from + 600 else band.upTo
			return (counts[Analytics.SESSION_BANDS[1].name] or 0) / total, (from + upTo) / 120
		end
		from = band.upTo
	end
	return nil, nil
end

function Query.fetch(universeId: string, date: string, key: string, http: Http): Result
	local response = http(Query.request(universeId, date, key))
	if not response.ok then
		error(`analytics query for universe {universeId} failed: HTTP {response.status}`, 0)
	end
	return Query.parse(response.body)
end

return Query
