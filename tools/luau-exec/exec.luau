--!strict
-- Open Cloud Luau Execution: saves the built place as a new version of the private test place,
-- runs one task per shard (each returns { passed, failed, failures }) and sums the results.
-- I/O is injected (read, http, sleep) so specs can fake it. Never calls out without the key.
local Exec = {}

local API = "https://apis.roblox.com"
Exec.MAX_SHARDS = 10 -- Luau Execution runs at most 10 tasks at once per place

export type Options = {
	universeId: string?,
	placeId: string?,
	key: string?,
	shards: number,
	dryRun: boolean,
	script: (shard: number, shards: number) -> string,
	read: () -> string,
	http: (request: any) -> { ok: boolean, status: number, body: any },
	sleep: (number) -> (),
	maxPolls: number?,
}
export type Result = { status: string, message: string, passed: number?, failed: number? }

-- The Luau each task runs: the place's EngineTests runner for one shard, returning its summary.
function Exec.script(shard: number, shards: number): string
	return `return require(game:GetService("ServerScriptService"):WaitForChild("EngineTests"))({shard}, {shards})`
end

function Exec.run(opts: Options): Result
	local universe, place = opts.universeId, opts.placeId
	if not universe or universe == "" or not place or place == "" then
		return { status = "skipped", message = "the test place is not configured" }
	end
	if opts.shards < 1 or opts.shards > Exec.MAX_SHARDS or opts.shards % 1 ~= 0 then
		return { status = "failed", message = `shards must be 1-{Exec.MAX_SHARDS}` }
	end
	local what = `{opts.shards} shard(s) on test place {place} (universe {universe})`
	if opts.dryRun then
		return { status = "dry-run", message = `would run {what}` }
	end
	local key = opts.key
	if not key or key == "" then
		return { status = "skipped", message = "ROBLOX_TEST_KEY is not set" }
	end
	local function call(method: string, path: string, body: any, contentType: string?)
		local headers = { ["x-api-key"] = key, ["Content-Type"] = contentType }
		return opts.http({ url = `{API}/{path}`, method = method, headers = headers, body = body })
	end

	local saved = call(
		"POST",
		`universes/v1/{universe}/places/{place}/versions?versionType=Saved`,
		opts.read(),
		"application/octet-stream"
	)
	local version = saved.ok and saved.body and saved.body.versionNumber
	if not version then
		return { status = "failed", message = `saving the test place returned {saved.status}` }
	end
	local pending = {}
	for shard = 1, opts.shards do
		local started = call(
			"POST",
			`cloud/v2/universes/{universe}/places/{place}/versions/{version}/luau-execution-session-tasks`,
			{ script = opts.script(shard, opts.shards), timeout = "300s" },
			"application/json"
		)
		if not (started.ok and started.body and started.body.path) then
			return {
				status = "failed",
				message = `starting shard {shard} returned {started.status}`,
			}
		end
		pending[shard] = started.body.path
	end

	local passed, failed = 0, 0
	for _ = 1, opts.maxPolls or 150 do
		for shard, path in pending do
			local poll = call("GET", `cloud/v2/{path}`)
			local state = poll.ok and poll.body and poll.body.state
			if state == "COMPLETE" then
				local summary = poll.body.output
					and poll.body.output.results
					and poll.body.output.results[1]
				if type(summary) ~= "table" then
					return { status = "failed", message = `shard {shard} returned no summary` }
				end
				passed += summary.passed or 0
				failed += summary.failed or 0
				pending[shard] = nil
			elseif state == "FAILED" or state == "CANCELLED" or not poll.ok then
				local reason = poll.body and poll.body.error and poll.body.error.message
				return {
					status = "failed",
					message = `shard {shard}: {reason or state or poll.status}`,
				}
			end
		end
		if next(pending) == nil then
			local status = if failed == 0 then "passed" else "failed"
			local message = `{passed} passed, {failed} failed across {what}`
			return { status = status, message = message, passed = passed, failed = failed }
		end
		opts.sleep(2)
	end
	return { status = "failed", message = `{what} did not finish in time` }
end

return Exec
