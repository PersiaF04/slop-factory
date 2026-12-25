--!strict
-- Nightly kill/keep job: query each published game's metrics and add a verdict.
-- I/O is injected (http) so specs replay the recorded fixture. Never queries without a key.
local Audience = require("../factory/audience")
local Query = require("./query")
local Tiers = require("./tiers")
local Verdict = require("./verdict")

export type Options = {
	specs: { any },
	key: string?,
	date: string,
	thresholds: Verdict.Thresholds,
	http: Query.Http,
}

local Job = {}

function Job.run(opts: Options): { status: string, message: string, report: any? }
	if not opts.key or opts.key == "" then
		return { status = "skipped", message = "ROBLOX_OPEN_CLOUD_KEY is not set" }
	end
	local games, failures = {}, 0
	for _, spec in opts.specs do
		local universeId = spec.publish and spec.publish.universeId
		if universeId then
			local row: any =
				{ slug = spec.slug, name = spec.name, universeId = tostring(universeId) }
			row.audience = spec.audience or Audience.DEFAULT
			local ok, result = pcall(Query.fetch, row.universeId, opts.date, opts.key, opts.http)
			if ok then
				for field, value in result do
					row[field] = value
				end
			else
				failures += 1
				row.error = tostring(result)
			end
			row.verdict, row.reason = Verdict.explain(row, opts.thresholds)
			table.insert(games, row)
		end
	end
	local report = {
		date = opts.date,
		thresholds = opts.thresholds,
		games = games,
		tiers = Tiers.split(games),
	}
	local message = `{#games} games, {failures} failed`
	return { status = if failures > 0 then "failed" else "ok", message = message, report = report }
end

return Job
