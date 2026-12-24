-- lune run tools/publish <dev|live> <spec.yaml> <place.rbxl> [--dry-run]
-- Needs ROBLOX_OPEN_CLOUD_KEY unless --dry-run; skips with a notice when the key or ids are absent.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Publish = require("./publish")

local target, specPath, rbxlPath = process.args[1], process.args[2], process.args[3]
local dryRun = table.find(process.args, "--dry-run") ~= nil
if (target ~= "dev" and target ~= "live") or not specPath or not rbxlPath then
	print("usage: lune run tools/publish <dev|live> <spec.yaml> <place.rbxl> [--dry-run]")
	process.exit(2)
end

local spec = serde.decode("yaml", fs.readFile(specPath))
local request = Publish.plan(spec, target, fs.readFile(rbxlPath))
if not request then
	print(`::notice::{specPath} has no publish ids for {target}; skipping`)
	process.exit(0)
end
if dryRun then
	print(`dry run: {request.method} {request.url} ({#(request.body or "")} bytes)`)
	process.exit(0)
end
local key = process.env.ROBLOX_OPEN_CLOUD_KEY
if not key or key == "" then
	print("::notice::ROBLOX_OPEN_CLOUD_KEY is not set; skipping publish")
	process.exit(0)
end
local body = Publish.run(function(req)
	local res = net.request({ method = req.method, url = req.url, headers = req.headers, body = req.body })
	return { status = res.statusCode, body = if res.body ~= "" then serde.decode("json", res.body) else {} }
end, request, key, function(s)
	task.wait(s)
end)
print(`published {spec.slug} ({target}): {serde.encode("json", body)}`)
