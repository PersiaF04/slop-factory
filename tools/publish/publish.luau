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
	local places = { dev = config.devPlaceId, live = config.livePlaceId }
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

-- The place, then (once it is published) any spec badge still missing a badgeId.
function Publish.all(opts: Options, icon: () -> string): { { status: string, message: string } }
	local results: { { status: string, message: string } } = { Publish.run(opts) }
	if results[1].status == "published" then
		table.insert(
			results,
			Badges.create({ spec = opts.spec, key = opts.key, http = opts.http, icon = icon })
		)
	end
	return results
end

return Publish
