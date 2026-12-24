local Publish = require("../tools/publish/publish")

local spec = { publish = { universeId = 11, devPlaceId = 22, livePlaceId = 33 } }

return function(t)
	t.test("plans the dev and live place requests", function()
		local dev = Publish.plan(spec, "dev", "BIN")
		t.expect(dev and string.find(dev.url, "/universes/v1/11/places/22/versions?versionType=Published", 1, true))
		local live = Publish.plan(spec, "live", "BIN")
		t.expect(live and string.find(live.url, "/places/33/", 1, true) and live.body == "BIN")
	end)

	t.test("games without publish ids are skipped", function()
		t.expect(Publish.plan({}, "dev", "BIN") == nil)
		t.expect(Publish.plan({ publish = { universeId = 1 } }, "live", "BIN") == nil)
	end)

	t.test("a version-only response is done without polling", function()
		local calls = 0
		local body = Publish.run(function(req)
			calls += 1
			t.expect(req.headers["x-api-key"] == "k")
			return { status = 200, body = { versionNumber = 7 } }
		end, Publish.plan(spec, "dev", "B") :: any, "k", function() end)
		t.expect(calls == 1 and body.versionNumber == 7)
	end)

	t.test("polls the operation until done", function()
		local responses = {
			{ status = 200, body = { path = "op/1", done = false } },
			{ status = 200, body = { path = "op/1", done = false } },
			{ status = 200, body = { path = "op/1", done = true } },
		}
		local calls, sleeps = 0, 0
		local body = Publish.run(function(req)
			calls += 1
			if calls > 1 then
				t.expect(req.method == "GET" and string.find(req.url, "/op/1", 1, true))
			end
			return responses[calls]
		end, Publish.plan(spec, "live", "B") :: any, "k", function()
			sleeps += 1
		end)
		t.expect(calls == 3 and sleeps == 2 and body.done == true)
	end)

	t.test("errors on HTTP failure and on timeout", function()
		local req = Publish.plan(spec, "dev", "B") :: any
		t.expect(not pcall(Publish.run, function()
			return { status = 403, body = {} }
		end, req, "k", function() end))
		t.expect(not pcall(Publish.run, function()
			return { status = 200, body = { path = "op/1", done = false } }
		end, req, "k", function() end, 3))
	end)
end
