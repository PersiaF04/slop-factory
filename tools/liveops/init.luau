-- lune run tools/liveops <slug> <config.json> [dry-run]; the key comes from ROBLOX_OPEN_CLOUD_KEY.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Args = require("../args")
local LiveOps = require("./liveops")
local Load = require("./load")

local slug, path = process.args[1], process.args[2]
assert(slug and path, "usage: lune run tools/liveops <slug> <config.json> [dry-run]")
local config, problem = Load.json(path)
if not config then
	print(`liveops: {problem}`)
	process.exit(1)
end
local result = LiveOps.run({
	spec = serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`)),
	config = config,
	key = process.env.ROBLOX_OPEN_CLOUD_KEY,
	dryRun = Args.dryRun(process.args),
	http = function(request)
		local response = net.request(request)
		return { ok = response.ok, status = response.statusCode }
	end,
	encode = function(value)
		return serde.encode("json", value)
	end,
})
local prefix = ({ skipped = "::notice::liveops skipped: ", failed = "::error::" })[result.status]
print((prefix or "") .. result.message)
process.exit(if result.status == "failed" then 1 else 0)
