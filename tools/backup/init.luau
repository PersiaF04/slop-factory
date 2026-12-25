-- lune run tools/backup <slug> <out.json>: snapshots the game's saves (key: ROBLOX_OPEN_CLOUD_KEY).
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Backup = require("./backup")

local slug, out = process.args[1], process.args[2]
assert(slug and out, "usage: lune run tools/backup <slug> <out.json>")
local result = Backup.snapshot({
	spec = serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`)),
	key = process.env.ROBLOX_OPEN_CLOUD_KEY,
	now = os.time,
	http = function(request)
		local response = net.request(request)
		local ok, body = pcall(serde.decode, "json", response.body)
		return { ok = response.ok, status = response.statusCode, body = if ok then body else nil }
	end,
})
if result.snapshot then
	fs.writeFile(out, serde.encode("json", result.snapshot, true))
end
local prefix = ({ skipped = "::notice::backup skipped: ", failed = "::error::" })[result.status]
print((prefix or "") .. result.message)
process.exit(if result.status == "failed" then 1 else 0)
