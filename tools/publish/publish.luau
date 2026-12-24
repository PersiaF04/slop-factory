-- Open Cloud place publishing. HTTP and sleep are injected so tests never touch the network.
local Publish = {}

export type Request = { method: string, url: string, headers: { [string]: string }, body: string? }
export type Response = { status: number, body: { [string]: any } }

local API = "https://apis.roblox.com"

-- target is "dev" (merge to main) or "live" (release tag). Returns nil when the game has no ids.
function Publish.plan(spec: any, target: string, rbxl: string): Request?
	local ids = spec.publish
	if not ids then
		return nil
	end
	local placeId = if target == "live" then ids.livePlaceId else ids.devPlaceId
	if not placeId then
		return nil
	end
	return {
		method = "POST",
		url = `{API}/universes/v1/{ids.universeId}/places/{placeId}/versions?versionType=Published`,
		headers = { ["Content-Type"] = "application/octet-stream" },
		body = rbxl,
	}
end

local function done(body: { [string]: any }): boolean
	-- A response with only a version number is done; an operation is done when it says so.
	return body.path == nil or body.done == true
end

-- Sends the request, then polls the returned operation until it is done.
function Publish.run(http: (Request) -> Response, request: Request, key: string, sleep: (number) -> (), maxPolls: number?)
	request.headers["x-api-key"] = key
	local res = http(request)
	if res.status ~= 200 then
		error(`publish failed: HTTP {res.status}`)
	end
	local polls = 0
	while not done(res.body) do
		polls += 1
		if polls > (maxPolls or 60) then
			error("publish timed out waiting for the operation")
		end
		sleep(2)
		res = http({ method = "GET", url = `{API}/{res.body.path}`, headers = { ["x-api-key"] = key } })
		if res.status ~= 200 then
			error(`publish poll failed: HTTP {res.status}`)
		end
	end
	return res.body
end

return Publish
