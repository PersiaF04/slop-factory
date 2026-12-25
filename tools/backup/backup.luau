--!strict
-- Snapshots a game's save DataStore through Open Cloud (DataStores v2). I/O is injected
-- (http, now) so specs can replay recorded responses. Skips cleanly without a key.
local Backup = {}

local API = "https://apis.roblox.com/cloud/v2"

export type Response = { ok: boolean, status: number, body: any }
export type Options = {
	spec: any,
	key: string?,
	http: (request: any) -> Response,
	now: () -> number,
}
export type Snapshot = {
	universeId: number,
	dataStore: string,
	takenAt: number,
	entries: { [string]: any },
}

local function encode(text: string): string
	return (
		string.gsub(text, "[^%w%-_%.~]", function(c)
			return string.format("%%%02X", string.byte(c))
		end)
	)
end

-- The DataStore Saves writes to: ProfileStore's store is named after the game (Config.name).
function Backup.base(spec: any): string
	return `{API}/universes/{spec.publish.universeId}/data-stores/{encode(spec.name)}/entries`
end

function Backup.snapshot(opts: Options): { status: string, message: string, snapshot: Snapshot? }
	local spec = opts.spec
	if not spec.publish then
		return { status = "skipped", message = `{spec.slug} has no publish block` }
	end
	if not opts.key or opts.key == "" then
		return { status = "skipped", message = "ROBLOX_OPEN_CLOUD_KEY is not set" }
	end
	local headers = { ["x-api-key"] = opts.key }
	local base = Backup.base(spec)
	local entries, count, token = {}, 0, ""
	repeat
		local list = opts.http({
			url = `{base}?maxPageSize=256`
				.. (if token ~= "" then `&pageToken={encode(token)}` else ""),
			method = "GET",
			headers = headers,
		})
		if not list.ok then
			return {
				status = "failed",
				message = `listing {spec.slug} saves returned {list.status}`,
			}
		end
		for _, item in list.body.dataStoreEntries or {} do
			local entry =
				opts.http({ url = `{base}/{encode(item.id)}`, method = "GET", headers = headers })
			if not entry.ok then
				return { status = "failed", message = `reading {item.id} returned {entry.status}` }
			end
			entries[item.id] = entry.body.value
			count += 1
		end
		token = list.body.nextPageToken or ""
	until token == ""
	return {
		status = "saved",
		message = `backed up {count} saves of {spec.slug}`,
		snapshot = {
			universeId = spec.publish.universeId,
			dataStore = spec.name,
			takenAt = opts.now(),
			entries = entries,
		},
	}
end

-- Writes a snapshot back: every entry, or only `Player_<userId>` when userId is given.
-- Without `confirm` it only reports what it would overwrite. Restore while the affected
-- players are out of the game, or their live session will save over the restored data.
function Backup.restore(
	opts: Options & { snapshot: Snapshot, userId: number?, confirm: boolean }
): { status: string, message: string }
	local spec, snapshot = opts.spec, opts.snapshot
	local universeId = spec.publish and spec.publish.universeId
	if snapshot.universeId ~= universeId or snapshot.dataStore ~= spec.name then
		return { status = "failed", message = `snapshot is not of {spec.slug}'s saves` }
	end
	local ids = {}
	for id in snapshot.entries do
		if not opts.userId or id == `Player_{opts.userId}` then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	if #ids == 0 then
		return { status = "failed", message = "the snapshot has no matching saves" }
	end
	local what =
		`{#ids} saves of {spec.slug} from {os.date("!%Y-%m-%d %H:%M", snapshot.takenAt)} UTC`
	if not opts.confirm then
		return { status = "dry-run", message = `would restore {what}: {table.concat(ids, ", ")}` }
	end
	if not opts.key or opts.key == "" then
		return { status = "failed", message = "ROBLOX_OPEN_CLOUD_KEY is not set" }
	end
	for _, id in ids do
		local response = opts.http({
			url = `{Backup.base(spec)}/{encode(id)}?allowMissing=true`,
			method = "PATCH",
			headers = { ["x-api-key"] = opts.key, ["Content-Type"] = "application/json" },
			body = { value = snapshot.entries[id] },
		})
		if not response.ok then
			return { status = "failed", message = `restoring {id} returned {response.status}` }
		end
	end
	return { status = "restored", message = `restored {what}` }
end

return Backup
