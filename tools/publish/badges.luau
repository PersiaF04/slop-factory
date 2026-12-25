--!strict
-- Creates the spec's badges through Open Cloud (legacy-badges) at publish time. Only badges
-- without a `badgeId` are created; each request carries an idempotency key per game and badge,
-- and expectedCost 0, so a repeat publish neither duplicates a badge nor spends Robux.
-- Without a key it skips cleanly. The new ids are reported for the owner to add to the spec.
local Badges = {}

-- Roblox's own reason, so a failed call explains itself in the CI log.
function Badges.reason(body: any): string
	if type(body) == "table" then
		local first = type(body.errors) == "table" and body.errors[1]
		local text = body.message or (type(first) == "table" and first.message)
		return if text then `: {text}` else ""
	end
	return if type(body) == "string" and body ~= "" then `: {string.sub(body, 1, 200)}` else ""
end

local API = "https://apis.roblox.com"
local BOUNDARY = "slop-factory-badge-4c1d"

export type Options = {
	spec: any,
	key: string?,
	icon: () -> string,
	http: (request: any) -> { ok: boolean, status: number, body: any },
}

function Badges.multipart(spec: any, badge: any, icon: string): string
	local fields = {
		name = badge.name,
		description = badge.description,
		-- The API takes 1 (user funds) or 2 (group funds); a name such as "User" is a 400.
		paymentSourceType = "1",
		expectedCost = "0",
		isActive = "true",
		idempotencyKey = `{spec.slug}-{badge.id}`,
	}
	local parts = {}
	for _, field in
		{ "name", "description", "paymentSourceType", "expectedCost", "isActive", "idempotencyKey" }
	do
		table.insert(
			parts,
			`--{BOUNDARY}\r\nContent-Disposition: form-data; name="{field}"\r\n\r\n{fields[field]}\r\n`
		)
	end
	table.insert(
		parts,
		`--{BOUNDARY}\r\nContent-Disposition: form-data; name="files"; filename="{badge.id}.png"\r\n`
			.. `Content-Type: image/png\r\n\r\n{icon}\r\n--{BOUNDARY}--\r\n`
	)
	return table.concat(parts)
end

function Badges.create(
	opts: Options
): { status: string, message: string, created: { [string]: number } }
	local created = {}
	local missing = {}
	for _, badge in opts.spec.badges or {} do
		if not badge.badgeId then
			table.insert(missing, badge)
		end
	end
	if #missing == 0 or not opts.spec.publish then
		return { status = "skipped", message = "no badges to create", created = created }
	end
	if not opts.key or opts.key == "" then
		return {
			status = "skipped",
			message = "ROBLOX_OPEN_CLOUD_KEY is not set",
			created = created,
		}
	end
	local icon = opts.icon()
	local lines = {}
	for _, badge in missing do
		local response = opts.http({
			url = `{API}/legacy-badges/v1/universes/{opts.spec.publish.universeId}/badges`,
			method = "POST",
			headers = {
				["x-api-key"] = opts.key,
				["Content-Type"] = `multipart/form-data; boundary={BOUNDARY}`,
			},
			body = Badges.multipart(opts.spec, badge, icon),
		})
		local id = response.ok and response.body and tonumber(response.body.id)
		if not id then
			local why = Badges.reason(response.body)
			return {
				status = "failed",
				message = `creating badge {badge.id} returned {response.status}{why}`,
				created = created,
			}
		end
		created[badge.id] = id
		table.insert(lines, `{badge.id}: badgeId {id}`)
	end
	local message =
		`created badges, add to games/{opts.spec.slug}/spec.yaml: {table.concat(lines, ", ")}`
	return { status = "created", message = message, created = created }
end

return Badges
