-- lune run tools/publish <slug> <dev|live> [--dry-run]; the key comes from ROBLOX_OPEN_CLOUD_KEY.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Publish = require("./publish")

local slug, target = process.args[1], process.args[2]
assert(slug and target, "usage: lune run tools/publish <slug> <dev|live> [--dry-run]")
local result = Publish.run({
	spec = serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`)),
	target = target,
	key = process.env.ROBLOX_OPEN_CLOUD_KEY,
	dryRun = table.find(process.args, "--dry-run") ~= nil,
	read = function()
		return fs.readFile(`build/{slug}.rbxl`)
	end,
	http = function(request)
		local response = net.request(request)
		local ok, body = pcall(serde.decode, "json", response.body)
		return { ok = response.ok, status = response.statusCode, body = if ok then body else nil }
	end,
	sleep = task.wait,
})
local prefix = ({ skipped = "::notice::publish skipped: ", failed = "::error::" })[result.status]
print((prefix or "") .. result.message)
process.exit(if result.status == "failed" then 1 else 0)
