--!strict
-- The winners dashboard's export (tools/dashboard, fixtures/sample.json) from the nightly
-- report: per published game, the queried day (DAU, Robux as ARPDAU x DAU, ScriptError
-- count), that day's D1/D7/D30 cohort as player counts, and the repo's `v*` release tags (a live
-- publish ships every game, so they share them). Games whose query failed are left out.
local Export = {}

local function round(value: number?): number?
	return if value then math.floor(value + 0.5) else nil
end

-- `git for-each-ref --format='%(refname:short) %(creatordate:short)' refs/tags` output to
-- { date, version }, keeping only v* tags with an ISO date.
function Export.releases(tags: string): { { date: string, version: string } }
	local out = {}
	for version, date in string.gmatch(tags, "(v[%w%.%-]+) (%d%d%d%d%-%d%d%-%d%d)") do
		table.insert(out, { date = date, version = version })
	end
	return out
end

function Export.build(report: any, releases: { any }): any
	local games = {}
	for _, row in report.games do
		if not row.error then
			local robux = if row.arpdau and row.dau then round(row.arpdau * row.dau) else nil
			local cohorts = {}
			if row.cohort then
				table.insert(cohorts, {
					date = report.date,
					size = row.cohort,
					d1 = round(row.d1 and row.d1 * row.cohort),
					d7 = round(row.d7 and row.d7 * row.cohort),
					d30 = round(row.d30 and row.d30 * row.cohort),
				})
			end
			table.insert(games, {
				slug = row.slug,
				name = row.name,
				days = { { date = report.date, dau = row.dau, robux = robux, errors = row.errors } },
				releases = releases,
				cohorts = cohorts,
			})
		end
	end
	return { recordedAt = report.date, games = games }
end

return Export
