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

export type Result = { status: string, message: string, warnings: { string }? }

-- Monetization ids that cannot be real Roblox ids: placeholders below 1000000, or repeated.
function Publish.placeholderIds(spec: any): { string }
	local found, seen = {}, {}
	local monetization = spec.monetization or {}
	for _, kind in { "products", "passes" } do
		for _, entry in monetization[kind] or {} do
			seen[entry.id] = (seen[entry.id] or 0) + 1
		end
	end
	for _, kind in { "products", "passes" } do
		for i, entry in monetization[kind] or {} do
			local path = `monetization.{kind}[{i - 1}].id`
			if type(entry.id) ~= "number" or entry.id < 1000000 then
				table.insert(found, `{path} ({entry.id} is below 1000000)`)
			elseif seen[entry.id] > 1 then
				table.insert(found, `{path} ({entry.id} is repeated)`)
			end
		end
	end
	return found
end

function Publish.run(opts: Options): Result
	local config = opts.spec.publish
	if not config then
		return { status = "skipped", message = `{opts.spec.slug} has no publish block` }
	end
	local places = { dev = config.devPlaceId, live = config.livePlaceId }
	local placeId = places[opts.target]
	if not placeId then
		return { status = "failed", message = `unknown target {opts.target}` }
	end
	local bad = Publish.placeholderIds(opts.spec)
	if #bad > 0 and opts.target == "live" then
		return {
			status = "failed",
			message = `{opts.spec.slug} has placeholder monetization ids; replace {table.concat(bad, ", ")}`,
		}
	end
	local result = Publish.attempt(opts, config, placeId)
	if #bad > 0 then
		result.warnings = { `placeholder monetization ids to replace before live: {table.concat(bad, ", ")}` }
	end
	return result
end

function Publish.attempt(opts: Options, config: any, placeId: number): Result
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
		return { status = "failed", message = `upload of {what} returned {upload.status}` }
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

-- The place, then (once it is published) any spec badge still missing a badgeId.
function Publish.all(opts: Options, icon: () -> string): { Result }
	local results: { Result } = { Publish.run(opts) }
	if results[1].status == "published" then
		table.insert(
			results,
			Badges.create({ spec = opts.spec, key = opts.key, http = opts.http, icon = icon })
		)
	end
	return results
end

return Publish
