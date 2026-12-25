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
	-- Slugs running a paid ad test (factory.yaml `ads.running`): reported apart, not judged.
	adTests: { string }?,
}

local Job = {}

function Job.run(opts: Options): { status: string, message: string, report: any? }
	if not opts.key or opts.key == "" then
		return { status = "skipped", message = "ROBLOX_OPEN_CLOUD_KEY is not set" }
	end
	local games, ads, failures = {}, {}, 0
	local adTest = {}
	for _, slug in opts.adTests or {} do
		adTest[slug] = true
	end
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
			if adTest[row.slug] then
				row.reason = "ad cohort: reported apart, never judged as organic"
				table.insert(ads, row)
			else
				row.verdict, row.reason = Verdict.decide(row, opts.thresholds)
				table.insert(games, row)
			end
		end
	end
	local report = {
		date = opts.date,
		thresholds = opts.thresholds,
		games = games,
		ads = ads,
		tiers = Tiers.split(games),
	}
	local message = `{#games} games, {#ads} ad cohorts, {failures} failed`
	return { status = if failures > 0 then "failed" else "ok", message = message, report = report }
end

return Job
