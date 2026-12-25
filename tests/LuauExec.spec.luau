local Exec = require("../tools/luau-exec/exec")

local TASKS = "cloud/v2/universes/1/places/2/versions/7/luau-execution-session-tasks"

-- Fakes Open Cloud: saving returns version 7, each task is `states[shard]` in turn per poll.
local function run(overrides: any, states: { { any } }?)
	local calls, polls = {}, {}
	local opts = {
		universeId = "1",
		placeId = "2",
		key = "k",
		shards = 2,
		dryRun = false,
		script = function(shard, shards)
			return `return run({shard}, {shards})`
		end,
		read = function()
			return "rbxl"
		end,
		http = function(request)
			table.insert(calls, request)
			if string.find(request.url, "versionType=Saved", 1, true) then
				return { ok = true, status = 200, body = { versionNumber = 7 } }
			elseif request.method == "POST" then
				return { ok = true, status = 200, body = { path = `tasks/{#calls - 1}` } }
			end
			local shard = tonumber(string.match(request.url, "tasks/(%d+)$"))
			polls[shard] = (polls[shard] or 0) + 1
			local list = (states or {})[shard] or { { state = "COMPLETE", passed = 3, failed = 0 } }
			local reply = list[math.min(polls[shard], #list)]
			local body = { state = reply.state, error = reply.error }
			if reply.state == "COMPLETE" then
				body.output = { results = { { passed = reply.passed, failed = reply.failed } } }
			end
			return { ok = true, status = 200, body = body }
		end,
		sleep = function() end,
	}
	for k, v in overrides do
		opts[k] = v
	end
	return Exec.run(opts), calls
end

return function(t)
	t.test("skips or dry-runs without a single request", function()
		local result, calls = run({ universeId = "" })
		t.expect(result.status == "skipped" and #calls == 0, "no test place")
		result, calls = run({ key = "" })
		t.expect(result.status == "skipped" and #calls == 0, "no key (forks)")
		result, calls = run({ dryRun = true, key = "" })
		t.expect(result.status == "dry-run" and #calls == 0)
		t.expect(result.message == "would run 2 shard(s) on test place 2 (universe 1)")
		t.expect(run({ shards = 11 }).status == "failed" and run({ shards = 0 }).status == "failed")
	end)

	t.test("saves the place, starts one task per shard and sums the results", function()
		local result, calls = run({}, {
			{ { state = "COMPLETE", passed = 4, failed = 0 } },
			{ { state = "PROCESSING" }, { state = "COMPLETE", passed = 5, failed = 0 } },
		})
		t.expect(result.status == "passed" and result.passed == 9 and result.failed == 0)
		local save = calls[1]
		t.expect(
			save.url == "https://apis.roblox.com/universes/v1/1/places/2/versions?versionType=Saved"
		)
		t.expect(save.body == "rbxl" and save.headers["x-api-key"] == "k")
		t.expect(calls[2].url == `https://apis.roblox.com/{TASKS}` and calls[3].url == calls[2].url)
		t.expect(
			calls[2].body.script == "return run(1, 2)"
				and calls[3].body.script == "return run(2, 2)"
		)
		t.expect(#calls == 6, "two polls for the slow shard, one for the quick one")
	end)

	t.test("fails on failing tests, failed tasks, bad uploads and timeouts", function()
		local result = run({}, { [2] = { { state = "COMPLETE", passed = 1, failed = 2 } } })
		t.expect(result.status == "failed" and result.failed == 2)
		result = run({}, { { { state = "FAILED", error = { message = "script error" } } } })
		t.expect(result.status == "failed" and string.find(result.message, "script error", 1, true))
		local denied = run({
			http = function()
				return { ok = false, status = 403 }
			end,
		})
		t.expect(denied.status == "failed" and string.find(denied.message, "403", 1, true))
		local stuck = run({ maxPolls = 3 }, { { { state = "PROCESSING" } } })
		t.expect(stuck.status == "failed" and string.find(stuck.message, "in time", 1, true))
	end)

	t.test("each shard runs the place's EngineTests runner", function()
		local script = Exec.script(2, 3)
		t.expect(string.find(script, 'WaitForChild("EngineTests"))(2, 3)', 1, true) ~= nil)
	end)
end
