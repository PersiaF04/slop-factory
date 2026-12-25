-- lune run tools/luau-exec -- <place.rbxl> [--shards N] [--dry-run]. The narrow test key is
-- ROBLOX_TEST_KEY; the private test place is ROBLOX_TEST_UNIVERSE_ID / ROBLOX_TEST_PLACE_ID.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Exec = require("./exec")

local place = process.args[1]
assert(place, "usage: lune run tools/luau-exec -- <place.rbxl> [--shards N] [--dry-run]")
local shardsAt = table.find(process.args, "--shards")
local result = Exec.run({
	universeId = process.env.ROBLOX_TEST_UNIVERSE_ID,
	placeId = process.env.ROBLOX_TEST_PLACE_ID,
	key = process.env.ROBLOX_TEST_KEY,
	shards = if shardsAt then tonumber(process.args[shardsAt + 1]) or 0 else 1,
	dryRun = table.find(process.args, "--dry-run") ~= nil,
	script = Exec.script,
	read = function()
		return fs.readFile(place)
	end,
	http = function(request)
		if type(request.body) == "table" then
			request.body = serde.encode("json", request.body)
		end
		local response = net.request(request)
		local ok, body = pcall(serde.decode, "json", response.body)
		return { ok = response.ok, status = response.statusCode, body = if ok then body else nil }
	end,
	sleep = task.wait,
})
local prefix = ({ skipped = "::notice::engine tests skipped: ", failed = "::error::" })[result.status]
print((prefix or "") .. result.message)
process.exit(if result.status == "failed" then 1 else 0)
