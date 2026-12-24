local Publish = require("../tools/publish/publish")

local function run(overrides)
	local calls, logs = {}, {}
	local opts = {
		spec = { slug = "demo", publish = { universeId = 11, devPlaceId = 22, livePlaceId = 33 } },
		event = "push",
		ref = "refs/heads/main",
		key = "k",
		dryRun = false,
		rbxl = "bytes",
		http = function(req)
			table.insert(calls, req)
			return { statusCode = 200, body = "{}" }
		end,
		decode = function(text)
			return if text == "{}" then {} else { done = true, path = "ops/1" }
		end,
		wait = function() end,
		log = function(line)
			table.insert(logs, line)
		end,
	}
	for k, v in overrides or {} do
		opts[k] = v
	end
	return Publish.run(opts), calls, logs
end

return function(t)
	t.test("a PR never publishes, even with a key", function()
		local published, calls = run({ event = "pull_request", ref = "refs/pull/1/merge" })
		t.expect(published == false and #calls == 0)
		t.expect(Publish.target("pull_request", "refs/heads/main") == nil)
	end)

	t.test("main saves to the DEV place, a v tag publishes to the live place", function()
		local _dev, calls = run()
		t.expect(#calls == 1 and calls[1].method == "POST" and calls[1].body == "bytes")
		t.expect(calls[1].url:find("/universes/v1/11/places/22/versions?versionType=Saved", 1, true))
		local _live, tagged = run({ ref = "refs/tags/v1.0.0" })
		t.expect(tagged[1].url:find("/places/33/versions?versionType=Published", 1, true))
	end)

	t.test("dry run makes no request and needs no key", function()
		local published, calls = run({ dryRun = true, key = nil })
		t.expect(published == true and #calls == 0)
	end)

	t.test("skips cleanly without the key or without ids", function()
		local published, calls, logs = run({ key = "" })
		t.expect(published == false and #calls == 0 and logs[1]:find("ROBLOX_OPEN_CLOUD_KEY", 1, true))
		t.expect(run({ spec = { slug = "demo" } }) == false)
	end)

	t.test("polls the returned operation until it is done", function()
		local polls = 0
		local published, calls = run({
			http = function(req)
				polls += 1
				return { statusCode = 200, body = if polls < 3 then "op" else "done" }
			end,
			decode = function(text)
				return if text == "done" then { path = "ops/1", done = true } else { path = "ops/1" }
			end,
		})
		t.expect(published == true and polls == 3)
	end)
end
