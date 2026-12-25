--!strict
-- Writes a game's live config (prices, odds, events) to the DataStore entry RemoteConfig reads,
-- through Open Cloud. I/O is injected so specs can fake it; refuses a schedule that fails
-- LiveEvents.validate and never writes without a key. Events are first checked against the
-- spec's `liveops.events` schema (tools/factory/common.schema.json), the one source of truth.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local LiveEvents = require("../../packages/framework/src/LiveEvents")
local Schema = require("../factory/schema")

local COMMON = serde.decode("json", fs.readFile("tools/factory/common.schema.json"))
local EVENTS = COMMON.liveops.properties.events

local LiveOps = {}

LiveOps.STORE, LiveOps.ENTRY = "LiveConfig", "live"

export type Options = {
	spec: any,
	config: any,
	key: string?,
	dryRun: boolean,
	http: (request: any) -> { ok: boolean, status: number },
	encode: (value: any) -> string,
}

function LiveOps.run(opts: Options): { status: string, message: string }
	local universe = opts.spec.publish and opts.spec.publish.universeId
	if not universe then
		return { status = "failed", message = `{opts.spec.slug} has no publish.universeId` }
	elseif type(opts.config) ~= "table" then
		return { status = "failed", message = "config must be a JSON object" }
	end
	local events = opts.config.events or {}
	local errors = {}
	for _, message in Schema.validate(EVENTS, events) do
		table.insert(errors, "events" .. (string.gsub(message, "^%(root%)", "")))
	end
	if #errors == 0 then
		errors = LiveEvents.validate(events)
	end
	if #errors > 0 then
		return { status = "failed", message = `config rejected: {table.concat(errors, "; ")}` }
	end
	local what = `live config for {opts.spec.slug} (universe {universe})`
	if opts.dryRun then
		return { status = "dry-run", message = `would write {what}` }
	elseif not opts.key or opts.key == "" then
		return { status = "skipped", message = "ROBLOX_OPEN_CLOUD_KEY is not set" }
	end
	local response = opts.http({
		url = `https://apis.roblox.com/cloud/v2/universes/{universe}/data-stores/{LiveOps.STORE}/entries/{LiveOps.ENTRY}?allowMissing=true`,
		method = "PATCH",
		headers = { ["x-api-key"] = opts.key, ["Content-Type"] = "application/json" },
		body = opts.encode({ value = opts.config }),
	})
	if not response.ok then
		return { status = "failed", message = `writing {what} returned {response.status}` }
	end
	return { status = "written", message = `wrote {what}` }
end

return LiveOps
