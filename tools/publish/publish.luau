-- Open Cloud place publishing, with the HTTP client injected so tests never touch the network.
local Publish = {}

local API = "https://apis.roblox.com"
local POLLS = 30

-- Which place gets which version type. A pull request, or any other ref, never publishes.
function Publish.target(event: string, ref: string): (string?, string?)
	if event ~= "push" then
		return nil, nil
	elseif ref == "refs/heads/main" then
		return "devPlaceId", "Saved"
	elseif string.match(ref, "^refs/tags/v") then
		return "livePlaceId", "Published"
	end
	return nil, nil
end

-- opts: spec, event, ref, key (nil when the secret is absent), dryRun, rbxl (file contents),
-- http (Request -> Response), wait (seconds -> ()), log (string -> ()).
-- Returns true when it published (or would have), false when it skipped.
function Publish.run(opts: any): boolean
	local field, versionType = Publish.target(opts.event, opts.ref)
	local ids = opts.spec.publish
	if not field then
		opts.log(`skip: {opts.event} {opts.ref} does not publish`)
		return false
	elseif not ids then
		opts.log(`skip: {opts.spec.slug} has no publish ids in its spec`)
		return false
	end
	local url = `{API}/universes/v1/{ids.universeId}/places/{ids[field]}/versions?versionType={versionType}`
	if opts.dryRun then
		opts.log(`dry run: would POST {url}`)
		return true
	elseif not opts.key or opts.key == "" then
		opts.log("skip: ROBLOX_OPEN_CLOUD_KEY is not set")
		return false
	end
	local headers = { ["x-api-key"] = opts.key }
	local res = opts.http({ url = url, method = "POST", headers = headers, body = opts.rbxl })
	if res.statusCode ~= 200 then
		error(`publish failed: HTTP {res.statusCode} {res.body}`)
	end
	local body = opts.decode(res.body)
	-- If an operation comes back, poll it until done.
	for _ = 1, POLLS do
		if not body.path or body.done then
			opts.log(`published {opts.spec.slug} ({versionType})`)
			return true
		end
		opts.wait(2)
		res = opts.http({ url = `{API}/{body.path}`, method = "GET", headers = headers })
		if res.statusCode ~= 200 then
			error(`publish poll failed: HTTP {res.statusCode} {res.body}`)
		end
		body = opts.decode(res.body)
	end
	error("publish operation did not finish in time")
end

return Publish
