local Backup = require("../tools/backup/backup")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local SPEC = { slug = "kite-rush", name = "Kite Rush", publish = { universeId = 1 } }

local function recorded(name: string)
	return {
		ok = true,
		status = 200,
		body = serde.decode("json", fs.readFile(`tests/fixtures/opencloud/{name}.json`)),
	}
end

-- Replays recorded Open Cloud responses: two list pages, then one entry per id.
local function run(overrides: any, fail: string?)
	local calls = {}
	local opts = {
		spec = SPEC,
		key = "k",
		now = function()
			return 1766620800
		end,
		http = function(request)
			table.insert(calls, request)
			if fail and string.find(request.url, fail, 1, true) then
				return { ok = false, status = 429, body = nil }
			end
			if string.find(request.url, "?maxPageSize", 1, true) then
				return recorded(
					if string.find(request.url, "pageToken", 1, true)
						then "datastore-list-2"
						else "datastore-list-1"
				)
			end
			return recorded("datastore-entry")
		end,
	}
	for k, v in overrides do
		opts[k] = v
	end
	return Backup.snapshot(opts), calls
end

return function(t)
	t.test("pages through every save and keeps the raw values", function()
		local result, calls = run({})
		local snapshot = result.snapshot :: any
		t.expect(result.status == "saved" and #calls == 5, result.message)
		t.expect(snapshot.dataStore == "Kite Rush" and snapshot.takenAt == 1766620800)
		t.expect(snapshot.entries.Player_303.Data.currencies.Breeze == 52000)
		t.expect(calls[1].headers["x-api-key"] == "k")
		t.expect(string.find(calls[1].url, "/data-stores/Kite%20Rush/entries?", 1, true) ~= nil)
		t.expect(string.find(calls[4].url, "pageToken=page%2F2%2B", 1, true) ~= nil, calls[4].url)
	end)

	t.test("skips without a request when the key or publish block is absent", function()
		local noKey, calls = run({ key = "" })
		local noPublish = run({ spec = { slug = "x", name = "X" } })
		t.expect(noKey.status == "skipped" and #calls == 0 and noPublish.status == "skipped")
	end)

	t.test("a failed request fails the backup instead of saving a partial one", function()
		local result = run({}, "Player_202")
		t.expect(result.status == "failed" and result.snapshot == nil, result.message)
	end)

	t.test("the nightly workflow snapshots every game and keeps it", function()
		local workflow = fs.readFile(".github/workflows/backup.yml")
		for _, needle in
			{
				"schedule:",
				"for spec in games/*/spec.yaml",
				"lune run tools/backup",
				"retention-days",
			}
		do
			t.expect(string.find(workflow, needle, 1, true), `backup.yml lacks {needle}`)
		end
	end)
end
