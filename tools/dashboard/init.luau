-- lune run tools/dashboard <export.json> <out.html> [analytics.json]
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Render = require("./render")

local input, output = process.args[1], process.args[2]
if not input or not output then
	print("usage: lune run tools/dashboard <export.json> <out.html> [analytics.json]")
	process.exit(2)
end
local function read(path: string): any
	return serde.decode("json", fs.readFile(path))
end
local verdicts = process.args[3]
-- Each game's market trace (#294) from its spec, when factory ideas drafted it.
local traces = {}
for _, slug in fs.readDir("games") do
	local spec = `games/{slug}/spec.yaml`
	if fs.isFile(spec) then
		traces[slug] = serde.decode("yaml", fs.readFile(spec)).market
	end
end
fs.writeFile(output, Render.html(read(input), if verdicts then read(verdicts) else nil, traces))
print(`wrote {output}`)
