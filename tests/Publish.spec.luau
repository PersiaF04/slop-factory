local fs = require("@lune/fs")
local Publish = require("../tools/publish/publish")

local SPEC = { slug = "demo", publish = { universeId = 1, devPlaceId = 2, livePlaceId = 3 } }

local function run(overrides: any, replies: { any }?)
	local calls = {}
	local opts = {
		spec = SPEC,
		target = "dev",
		key = "k",
		dryRun = false,
		read = function()
			return "rbxl"
		end,
		http = function(request)
			table.insert(calls, request)
			return (replies or { { ok = true, status = 200, body = {} } })[#calls]
		end,
		sleep = function() end,
	}
	for k, v in overrides do
		opts[k] = v
	end
	return Publish.run(opts), calls
end

local function reply(body: any)
	return { ok = true, status = 200, body = body }
end

local function withIds(products: { number }, passes: { number }): any
	local function entries(ids)
		local list = {}
		for _, id in ids do
			table.insert(list, { id = id, name = "x" })
		end
		return list
	end
	return {
		slug = "demo",
		publish = SPEC.publish,
		monetization = { products = entries(products), passes = entries(passes) },
	}
end

return function(t)
	t.test("live refuses placeholder or repeated ids, naming each path, even as a dry run", function()
		for _, dryRun in { false, true } do
			local result, calls = run({ spec = withIds({ 1 }, { 2000000, 2000000 }), target = "live", dryRun = dryRun })
			t.expect(result.status == "failed" and #calls == 0)
			t.expect(string.find(result.message, "monetization.products[0].id", 1, true) ~= nil)
			t.expect(string.find(result.message, "monetization.passes[0].id (2000000 is repeated)", 1, true) ~= nil)
			t.expect(string.find(result.message, "monetization.passes[1].id", 1, true) ~= nil)
		end
	end)

	t.test("dev only warns about placeholder ids and still publishes", function()
		local result, calls = run({ spec = withIds({ 1 }, {}) })
		t.expect(result.status == "published" and #calls == 1)
		t.expect(result.warnings ~= nil and string.find(result.warnings[1], "products[0].id", 1, true) ~= nil)
		t.expect(run({ spec = withIds({ 1 }, {}), dryRun = true }).warnings ~= nil)
	end)

	t.test("a spec with real distinct ids, or none, is clean", function()
		local result = run({ spec = withIds({ 1000001 }, { 1000002 }), target = "live" })
		t.expect(result.status == "published" and result.warnings == nil)
		t.expect(run({ target = "live" }).warnings == nil)
	end)

	t.test("dry run reports the plan and makes no request", function()
		local result, calls = run({ dryRun = true, key = nil })
		t.expect(result.status == "dry-run" and #calls == 0)
		t.expect(string.find(result.message, "dev place 2", 1, true) ~= nil)
	end)

	t.test("skips without a request when the key or publish block is absent", function()
		local result, calls = run({ key = "" })
		t.expect(result.status == "skipped" and #calls == 0)
		t.expect(run({ spec = { slug = "x" } }).status == "skipped")
	end)

	t.test("uploads the build to the dev or live place", function()
		local _, dev = run({})
		local _, live = run({ target = "live" })
		t.expect(string.find(dev[1].url, "/universes/v1/1/places/2/versions", 1, true) ~= nil)
		t.expect(string.find(live[1].url, "/places/3/", 1, true) ~= nil)
		t.expect(dev[1].headers["x-api-key"] == "k" and dev[1].body == "rbxl")
		t.expect(run({ target = "prod" }).status == "failed")
	end)

	t.test("polls the operation until done and fails on errors or timeout", function()
		local started = reply({ path = "ops/1" })
		local done, calls = run({}, { started, reply({ done = false }), reply({ done = true }) })
		t.expect(done.status == "published" and #calls == 3)
		t.expect(run({}, { { ok = false, status = 403 } }).status == "failed")
		t.expect(run({}, { started, reply({ done = true, error = {} }) }).status == "failed")
		local pending = { started }
		for i = 2, 40 do
			pending[i] = reply({ done = false })
		end
		t.expect(run({}, pending).status == "failed")
	end)

	t.test("CI installs tools from pinned release assets, never setup-rokit", function()
		-- setup-rokit asks the GitHub API for the latest rokit release, which rate-limits to 403.
		local ci = fs.readFile(".github/workflows/ci.yml")
		t.expect(string.find(ci, "setup-rokit", 1, true) == nil)
		local _, jobs = string.gsub(ci, "\n    runs%-on:", "")
		local _, installs = string.gsub(ci, "run: tools/ci%-tools%.sh", "")
		t.expect(installs == jobs, `{installs} toolchain steps for {jobs} jobs`)
	end)

	t.test("badges are created only after the place is published", function()
		local spec = {
			slug = "demo",
			publish = SPEC.publish,
			badges = { { id = "b", name = "B", description = "d" } },
		}
		local calls = {}
		local function all(replies: { any })
			table.clear(calls)
			local opts = {
				spec = spec,
				target = "dev",
				key = "k",
				dryRun = false,
				read = function()
					return "rbxl"
				end,
				http = function(request)
					table.insert(calls, request)
					return replies[#calls]
				end,
				sleep = function() end,
			}
			return Publish.all(opts :: any, function()
				return "PNG"
			end)
		end
		local results = all({ reply({}), reply({ id = 9 }) })
		t.expect(
			#results == 2
				and results[2].created.b == 9
				and string.find(calls[2].url, "/badges", 1, true)
		)
		results = all({ { ok = false, status = 500 } })
		t.expect(#results == 1 and results[1].status == "failed" and #calls == 1)
	end)

	t.test("CI publishes only on pushes to main or release tags, never pull requests", function()
		local ci = fs.readFile(".github/workflows/ci.yml")
		t.expect(string.find(ci, "if: github.event_name == 'push' && (", 1, true) ~= nil)
		t.expect(string.find(ci, "== 'pull_request'", 1, true) == nil)
	end)
end
