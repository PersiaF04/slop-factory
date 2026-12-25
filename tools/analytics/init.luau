-- lune run tools/analytics <out.json>: yesterday's metrics and a kill/iterate/keep/scale verdict
-- per published game (ad cohorts from factory.yaml `ads.running` apart), plus
-- dashboard-export.json beside it for tools/dashboard. The key comes from
-- ROBLOX_OPEN_CLOUD_KEY; without it the job skips.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Export = require("./export")
local Job = require("./job")
local Verdict = require("./verdict")

local output = process.args[1]
assert(output, "usage: lune run tools/analytics <out.json>")
local specs = {}
for _, slug in fs.readDir("games") do
	local path = `games/{slug}/spec.yaml`
	if fs.isFile(path) then
		table.insert(specs, serde.decode("yaml", fs.readFile(path)))
	end
end
local factory = if fs.isFile("factory.yaml")
	then serde.decode("yaml", fs.readFile("factory.yaml")) or {}
	else {}
local result = Job.run({
	specs = specs,
	adTests = factory.ads and factory.ads.running,
	key = process.env.ROBLOX_OPEN_CLOUD_KEY,
	date = os.date("!%Y-%m-%d", os.time() - 86400) :: string,
	thresholds = Verdict.validate(
		serde.decode("json", fs.readFile("tools/analytics/thresholds.json"))
	),
	http = function(request)
		local response = net.request({
			url = request.url,
			method = request.method,
			headers = request.headers,
			body = serde.encode("json", request.body),
		})
		local ok, body = pcall(serde.decode, "json", response.body)
		return { ok = response.ok, status = response.statusCode, body = if ok then body else nil }
	end,
})
if result.report then
	fs.writeFile(output, serde.encode("json", result.report, true))
	local tags = process.spawn("git", {
		"for-each-ref",
		"--format=%(refname:short) %(creatordate:short)",
		"refs/tags/v*",
	})
	local releases = Export.releases(if tags.ok then tags.stdout else "")
	local dir = string.match(output, "^(.*)/[^/]*$") or "."
	local export = Export.build(result.report, releases)
	fs.writeFile(`{dir}/dashboard-export.json`, serde.encode("json", export, true))
end
local prefix = ({ skipped = "::notice::analytics skipped: ", failed = "::error::analytics: " })[result.status]
print((prefix or "") .. result.message)
process.exit(if result.status == "failed" then 1 else 0)
