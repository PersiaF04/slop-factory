local fs = require("@lune/fs")
local Args = require("../tools/args")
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

return function(t)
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

	t.test("the afk target uploads to publish.afkPlaceId (#972)", function()
		local spec = {
			slug = "demo",
			publish = { universeId = 1, devPlaceId = 2, livePlaceId = 3, afkPlaceId = 4 },
		}
		local _, afk = run({ spec = spec, target = "afk" })
		t.expect(string.find(afk[1].url, "/places/4/", 1, true) ~= nil)
		-- Absent afkPlaceId refuses like any unknown target: the place can't be guessed.
		t.expect(run({ target = "afk" }).status == "failed")
	end)

	t.test("an event place target uploads to its publish.eventPlaceIds id (#1017)", function()
		local spec = {
			slug = "demo",
			publish = {
				universeId = 1,
				devPlaceId = 2,
				livePlaceId = 3,
				eventPlaceIds = { dune = 5 },
			},
		}
		local _, dune = run({ spec = spec, target = "dune" })
		t.expect(string.find(dune[1].url, "/places/5/", 1, true) ~= nil)
		-- 0 means Persia has not made the place yet: refused like an unknown target.
		spec.publish.eventPlaceIds.dune = 0
		t.expect(run({ spec = spec, target = "dune" }).status == "failed")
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
		-- No job may hang a runner forever: every job names its timeout (#600).
		local _, timeouts = string.gsub(ci, "timeout%-minutes:", "")
		t.expect(timeouts == jobs, `{timeouts} job timeouts for {jobs} jobs`)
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

	t.test("the README's dry-run command line reaches the arg parser", function()
		-- `lune run tools/publish kite-rush dev dry-run` — the bare word survives lune's
		-- own flag parser, and the `--` separator form still works for muscle memory.
		t.expect(Args.dryRun({ "kite-rush", "dev", "dry-run" }))
		t.expect(Args.dryRun({ "kite-rush", "dev", "--", "--dry-run" }))
		t.expect(not Args.dryRun({ "kite-rush", "dev" }))
	end)

	t.test("a dry-run without a publish block still prints the plan", function()
		local result = run({
			spec = {
				slug = "demo",
				badges = {
					{ id = "b1", name = "First Win" },
					{ id = "b2", name = "Old", badgeId = 5 },
				},
			},
			dryRun = true,
			key = nil,
		})
		t.expect(result.status == "dry-run")
		t.expect(string.find(result.message, "publish.universeId", 1, true) ~= nil)
		t.expect(string.find(result.message, "publish.livePlaceId", 1, true) ~= nil)
		t.expect(string.find(result.message, "would create badge First Win", 1, true) ~= nil)
		t.expect(
			string.find(result.message, "badge Old", 1, true) == nil,
			"owned badges aren't re-created"
		)
		t.expect(string.find(result.message, "maturity", 1, true) ~= nil)
	end)

	t.test("a publish block without dry-run still skips quietly", function()
		local result = run({ spec = { slug = "demo" }, dryRun = false })
		t.expect(result.status == "skipped")
	end)
	t.test(
		"live refuses placeholder or repeated ids by path; dev warns; clean specs pass",
		function()
			local spec = {
				slug = "demo",
				publish = SPEC.publish,
				monetization = {
					products = { { id = 1 }, { id = 2000001 } },
					passes = { { id = 2000001 } },
				},
				badges = { { id = "b", badgeId = 3 }, { id = "c" } },
			}
			local function all(target: string, dryRun: boolean)
				local calls = 0
				local opts = {
					spec = spec,
					target = target,
					key = "k",
					dryRun = dryRun,
					read = function()
						return "rbxl"
					end,
					http = function()
						calls += 1
						return reply({})
					end,
					sleep = function() end,
				}
				return Publish.all(opts :: any, function()
					return "PNG"
				end), calls
			end
			for _, dryRun in { false, true } do
				local results, calls = all("live", dryRun)
				local message = results[1].message
				t.expect(#results == 1 and results[1].status == "failed" and calls == 0, message)
				t.expect(
					string.find(message, "monetization.products[1].id = 1 (placeholder)", 1, true)
				)
				t.expect(
					string.find(message, "monetization.passes[1].id = 2000001 (repeats", 1, true)
				)
				t.expect(
					string.find(message, "badges[1].badgeId = 3 (placeholder)", 1, true),
					message
				)
				t.expect(
					not string.find(message, "products[2].id = ", 1, true),
					"a real id is fine"
				)
			end
			local dev = all("dev", false)
			t.expect(dev[1].status == "warning" and dev[2].status == "published", dev[1].message)
			spec.monetization = { products = { { id = 1000001 } }, passes = { { id = 1000002 } } }
			spec.badges = nil
			t.expect(
				#Publish.placeholders(spec) == 0 and all("live", false)[1].status == "published"
			)
		end
	)

	t.test("CI publishes only on pushes to main or release tags, never pull requests", function()
		local ci = fs.readFile(".github/workflows/ci.yml")
		t.expect(string.find(ci, "if: github.event_name == 'push' && (", 1, true) ~= nil)
		t.expect(string.find(ci, "== 'pull_request'", 1, true) == nil)
	end)
end
