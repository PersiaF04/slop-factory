local serde = require("@lune/serde")
local Load = require("../tools/liveops/load")
local LiveOps = require("../tools/liveops/liveops")

local spec = { slug = "demo", publish = { universeId = 42 } }
local good = { eggPrice = 80, events = { { id = "frost", startsAt = 10, endsAt = 20, boost = 1 } } }

local function run(overrides)
	local requests = {}
	local opts = {
		spec = spec,
		config = good,
		key = "k",
		dryRun = false,
		http = function(request)
			table.insert(requests, request)
			return { ok = overrides.status == nil, status = overrides.status or 200 }
		end,
		encode = function(value)
			return serde.encode("json", value)
		end,
	}
	for key, value in overrides do
		opts[key] = value
	end
	return LiveOps.run(opts :: any), requests
end

return function(t)
	t.test("writes the entry RemoteConfig reads", function()
		local result, requests = run({})
		t.expect(result.status == "written" and #requests == 1, result.message)
		local request = requests[1]
		t.expect(request.method == "PATCH" and request.headers["x-api-key"] == "k")
		t.expect(
			string.find(request.url, "/universes/42/data-stores/LiveConfig/entries/live?", 1, true)
		)
		t.expect(serde.decode("json", request.body).value.eggPrice == 80)
	end)

	t.test("a bad schedule is refused before any request", function()
		local bad = { events = { { id = "x", startsAt = 20, endsAt = 10 } } }
		local result, requests = run({ config = bad })
		t.expect(result.status == "failed" and #requests == 0, result.message)
	end)

	t.test("events outside the spec's liveops.events schema are refused", function()
		local odd = { events = { { id = "x", startsAt = 1, endsAt = 2, colour = "red" } } }
		local result, requests = run({ config = odd })
		t.expect(result.status == "failed" and #requests == 0)
		t.expect(
			string.find(result.message, "events[1].colour: is not allowed", 1, true),
			result.message
		)
	end)

	t.test("dry-run and a missing key never write", function()
		local dry, a = run({ dryRun = true })
		local keyless, b = run({ key = "" })
		t.expect(dry.status == "dry-run" and keyless.status == "skipped" and #a + #b == 0)
	end)

	t.test("the sample config is valid for kite-rush", function()
		local config, err = Load.json("tools/liveops/sample.json")
		t.expect(config ~= nil, err)
		local ids = {}
		for _, event in config.events do
			ids[event.id] = true
		end
		t.expect(ids["breeze-weekend"] and ids["thunder-ray-window"], "boost and limited item")
		local result = run({ config = config, dryRun = true })
		t.expect(result.status == "dry-run", result.message)
	end)

	t.test("a missing or invalid file is one line, never a stack trace", function()
		local config, err = Load.json("tools/liveops/nope.json")
		t.expect(config == nil and string.find(err, "no such file", 1, true) ~= nil, err)
		config, err = Load.json("README.md")
		t.expect(config == nil and string.find(err, "not JSON", 1, true) ~= nil, err)
	end)

	t.test("an HTTP error fails with its status", function()
		local result = run({ status = 403 })
		t.expect(
			result.status == "failed" and string.find(result.message, "403", 1, true),
			result.message
		)
	end)
end
