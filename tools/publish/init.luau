-- lune run tools/publish <spec.yaml> <place.rbxl> [--dry-run]
-- Reads GITHUB_EVENT_NAME, GITHUB_REF and ROBLOX_OPEN_CLOUD_KEY from the environment.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Publish = require("./publish")

local specPath, rbxlPath = process.args[1], process.args[2]
assert(specPath and rbxlPath, "usage: lune run tools/publish <spec.yaml> <place.rbxl> [--dry-run]")
local dryRun = table.find(process.args, "--dry-run") ~= nil
local ok, err = pcall(Publish.run, {
	spec = serde.decode("yaml", fs.readFile(specPath)),
	event = process.env.GITHUB_EVENT_NAME or "",
	ref = process.env.GITHUB_REF or "",
	key = process.env.ROBLOX_OPEN_CLOUD_KEY,
	dryRun = dryRun,
	rbxl = if dryRun then "" else fs.readFile(rbxlPath),
	http = net.request,
	decode = function(text: string)
		return serde.decode("json", text)
	end,
	wait = task.wait,
	log = print,
})
if not ok then
	print(`::error::{err}`)
	process.exit(1)
end
