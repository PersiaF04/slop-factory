-- lune run tools/publish <slug> <dev|live> [--dry-run]; the key comes from ROBLOX_OPEN_CLOUD_KEY.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Maturity = require("./maturity")
local Publish = require("./publish")

local slug, target = process.args[1], process.args[2]
assert(slug and target, "usage: lune run tools/publish <slug> <dev|live> [--dry-run]")
local spec = serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`))
local result = Publish.run({
	spec = spec,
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
-- The maturity label and answers the owner confirms in Creator Hub, in the job summary.
local summary = process.env.GITHUB_STEP_SUMMARY
if summary and summary ~= "" then
	local before = if fs.isFile(summary) then fs.readFile(summary) else ""
	fs.writeFile(summary, before .. Maturity.summary(spec))
else
	print(Maturity.summary(spec))
end
process.exit(if result.status == "failed" then 1 else 0)
