--!strict
-- Open Cloud place publishing. I/O is injected (read, http, sleep) so specs can fake it.
-- Never publishes without a key; dry-run only reports the plan.
local Badges = require("./badges")

local Publish = {}

local API = "https://apis.roblox.com"

export type Options = {
	spec: any,
	target: string,
	key: string?,
	dryRun: boolean,
	read: () -> string,
	http: (request: any) -> { ok: boolean, status: number, body: any },
	sleep: (number) -> (),
}

function Publish.run(opts: Options): { status: string, message: string }
	local config = opts.spec.publish
	if not config then
		if opts.dryRun then
			return { status = "dry-run", message = Publish.plan(opts.spec) }
		end
		return { status = "skipped", message = `{opts.spec.slug} has no publish block` }
	end
	local places = { dev = config.devPlaceId, live = config.livePlaceId, afk = config.afkPlaceId }
	for key, id in config.eventPlaceIds or {} do -- event places (#1017); 0 = not created yet
		places[key] = places[key] or (if id > 0 then id else nil)
	end
	local placeId = places[opts.target]
	if not placeId then
		return { status = "failed", message = `unknown target {opts.target}` }
	end
	local what = `{opts.spec.slug} to {opts.target} place {placeId} (universe {config.universeId})`
	if opts.dryRun then
		return { status = "dry-run", message = `would publish {what}` }
	end
	if not opts.key or opts.key == "" then
		return { status = "skipped", message = "ROBLOX_OPEN_CLOUD_KEY is not set" }
	end
	local upload = opts.http({
		url = `{API}/universes/v1/{config.universeId}/places/{placeId}/versions?versionType=Published`,
		method = "POST",
		headers = { ["x-api-key"] = opts.key, ["Content-Type"] = "application/octet-stream" },
		body = opts.read(),
	})
	if not upload.ok then
		return {
			status = "failed",
			message = `upload of {what} returned {upload.status}{Badges.reason(upload.body)}`,
		}
	end
	local path = upload.body and upload.body.path
	for _ = 1, if path then 30 else 0 do
		local headers = { ["x-api-key"] = opts.key }
		local poll = opts.http({ url = `{API}/{path}`, method = "GET", headers = headers })
		if not poll.ok or (poll.body and poll.body.error) then
			return { status = "failed", message = `publish of {what} failed ({poll.status})` }
		end
		if poll.body and poll.body.done then
			return { status = "published", message = `published {what}` }
		end
		opts.sleep(2)
	end
	if path then
		return { status = "failed", message = `publish of {what} did not finish in time` }
	end
	return { status = "published", message = `published {what}` }
end

-- What a dry-run reports for a game without a publish block: the badges it would
-- create, the maturity answers it prints, and the spec fields to add (#351).
function Publish.plan(spec: any): string
	local lines = {
		`{spec.slug} has no publish block`,
		`would publish: add publish.universeId, publish.devPlaceId and publish.livePlaceId to games/{spec.slug}/spec.yaml`,
	}
	for _, badge in spec.badges or {} do
		if badge.badgeId == nil then
			table.insert(lines, `would create badge {badge.name}`)
		end
	end
	table.insert(
		lines,
		"would print the maturity label and questionnaire answers to confirm in Creator Hub"
	)
	return table.concat(lines, "\n")
end

-- Real Roblox product, pass and badge ids are far above this; the sample specs use 1, 2, 3.
Publish.MIN_ID = 1000000

-- Each product, pass or badge id that is a placeholder (below MIN_ID) or used twice, by its
-- spec path, e.g. "monetization.products[1].id = 1 (placeholder)".
function Publish.placeholders(spec: any): { string }
	local problems, seen = {}, {}
	local function check(list: { any }?, path: string, field: string)
		for i, entry in list or {} do
			local id = entry[field]
			if id ~= nil then
				local at = `{path}[{i}].{field} = {id}`
				if type(id) ~= "number" or id < Publish.MIN_ID then
					table.insert(problems, `{at} (placeholder)`)
				elseif seen[id] then
					table.insert(problems, `{at} (repeats {seen[id]})`)
				end
				seen[id] = seen[id] or `{path}[{i}].{field}`
			end
		end
	end
	local monetization = spec.monetization or {}
	check(monetization.products, "monetization.products", "id")
	check(monetization.passes, "monetization.passes", "id")
	check(spec.badges, "badges", "badgeId")
	return problems
end

-- The place, then (once it is published) any spec badge still missing a badgeId. A live
-- publish (dry run included) with placeholder ids is refused, so players never get prompts
-- for products that don't exist or are someone else's; dev only warns.
function Publish.all(opts: Options, icon: () -> string): { { status: string, message: string } }
	local problems = if opts.spec.publish then Publish.placeholders(opts.spec) else {}
	local results: { { status: string, message: string } } = {}
	if #problems > 0 then
		local list = `replace in games/{opts.spec.slug}/spec.yaml: {table.concat(problems, ", ")}`
		if opts.target == "live" then
			return { { status = "failed", message = `live publish refused, {list}` } }
		end
		table.insert(results, { status = "warning", message = `placeholder ids, {list}` })
	end
	table.insert(results, Publish.run(opts))
	if results[#results].status == "published" then
		table.insert(
			results,
			Badges.create({ spec = opts.spec, key = opts.key, http = opts.http, icon = icon })
		)
	end
	return results
end

return Publish
