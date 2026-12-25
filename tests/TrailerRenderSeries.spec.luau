-- npm run render:series (#330): tools/trailer/render-series.ts renders each index.json plan to
-- <out>/<id>.mp4 and skips videos newer than their plan. --dry-run plans without rendering.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local SCRIPT = "tools/trailer/render-series.ts"
local ROOT = "build/test-render-series"

local function run(...: string)
	local args = { "--experimental-strip-types", "--no-warnings", SCRIPT, ... }
	return process.spawn("node", args)
end

return function(t)
	t.test("renders stale and missing videos, skips up-to-date ones", function()
		fs.writeDir(`{ROOT}/clips`)
		fs.writeDir(`{ROOT}/out`)
		local index = { { id = "fresh", format = "reveal" }, { id = "new" }, { id = "stale" } }
		fs.writeFile(`{ROOT}/clips/index.json`, serde.encode("json", index))
		fs.writeFile(`{ROOT}/clips/fresh.json`, "{}")
		fs.writeFile(`{ROOT}/out/fresh.mp4`, "video")
		fs.writeFile(`{ROOT}/clips/new.json`, "{}")
		fs.writeFile(`{ROOT}/out/stale.mp4`, "old video")
		task.wait(0.05)
		fs.writeFile(`{ROOT}/clips/stale.json`, "{}")
		local result = run(`{ROOT}/clips`, `{ROOT}/out`, "--dry-run")
		fs.removeDir(ROOT)
		local out = result.stdout
		t.expect(result.ok, out .. result.stderr)
		t.expect(string.find(out, "up to date fresh.mp4", 1, true) ~= nil, out)
		t.expect(string.find(out, "render new.mp4", 1, true) ~= nil, out)
		t.expect(string.find(out, "render stale.mp4", 1, true) ~= nil, out)
		t.expect(string.find(out, "2 rendered, 1 up to date", 1, true) ~= nil, out)
	end)

	t.test("fails on a plan index.json names but the folder lacks, and without args", function()
		fs.writeDir(`{ROOT}/clips`)
		fs.writeFile(`{ROOT}/clips/index.json`, serde.encode("json", { { id = "gone" } }))
		local missing = run(`{ROOT}/clips`, `{ROOT}/out`, "--dry-run")
		fs.removeDir(ROOT)
		t.expect(not missing.ok and string.find(missing.stdout, "names gone", 1, true) ~= nil)
		local bare = run()
		t.expect(bare.code == 2 and string.find(bare.stdout, "usage", 1, true) ~= nil)
	end)
end
