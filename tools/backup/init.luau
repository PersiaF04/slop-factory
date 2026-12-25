-- lune run tools/backup <slug> <out.json>: snapshots the game's saves.
-- lune run tools/backup restore <slug> <snapshot.json> [userId] [confirm]: writes a snapshot
-- back (one player or the whole game); without `confirm` it only lists what it would restore.
-- The key comes from ROBLOX_OPEN_CLOUD_KEY.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Backup = require("./backup")

local args = table.clone(process.args)
local restoring = args[1] == "restore"
if restoring then
	table.remove(args, 1)
end
local confirm = table.find(args, "confirm")
if confirm then
	table.remove(args, confirm)
end
local slug, file = args[1], args[2]
assert(
	slug and file,
	"usage: lune run tools/backup [restore] <slug> <file.json> [userId] [confirm]"
)
local opts = {
	spec = serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`)),
	key = process.env.ROBLOX_OPEN_CLOUD_KEY,
	now = os.time,
	http = function(request)
		if type(request.body) == "table" then
			request.body = serde.encode("json", request.body)
		end
		local response = net.request(request)
		local ok, body = pcall(serde.decode, "json", response.body)
		return { ok = response.ok, status = response.statusCode, body = if ok then body else nil }
	end,
}
local result
if restoring then
	opts.snapshot = serde.decode("json", fs.readFile(file))
	opts.userId = tonumber(args[3])
	opts.confirm = confirm ~= nil
	result = Backup.restore(opts)
else
	result = Backup.snapshot(opts)
	if result.snapshot then
		fs.writeFile(file, serde.encode("json", result.snapshot, true))
	end
end
local prefix = ({ skipped = "::notice::backup skipped: ", failed = "::error::" })[result.status]
print((prefix or "") .. result.message)
process.exit(if result.status == "failed" then 1 else 0)
