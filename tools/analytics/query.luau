--!strict
-- Analytics Query API (beta) client: one universe's D1/D7/D30, ARPDAU, ARPPU, DAU and
-- ScriptError custom-event count (docs/analytics.md) for a day.
-- `http` is injected so specs replay fixtures/query-response.json. The key only travels as
-- the x-api-key header. The beta's path and metric names are kept here, in one place, so a
-- change to the API is a change to this file.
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

export type Result = {
	cohort: number?,
	d1: number?,
	d7: number?,
	d30: number?,
	arpdau: number?,
	arppu: number?,
	dau: number?,
	errors: number?,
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
	local d1, d7 = byName[Query.METRICS.d1], byName[Query.METRICS.d7]
	if d1 and d7 and d1.cohortSize and d7.cohortSize then
		result.cohort = math.min(d1.cohortSize, d7.cohortSize)
	end
	return result
end

function Query.fetch(universeId: string, date: string, key: string, http: Http): Result
	local response = http(Query.request(universeId, date, key))
	if not response.ok then
		error(`analytics query for universe {universeId} failed: HTTP {response.status}`, 0)
	end
	return Query.parse(response.body)
end

return Query
