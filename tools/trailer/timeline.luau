-- lune run tools/trailer/timeline <output.log> <timeline.json>: pulls the last capture
-- timeline (Moments.capture, docs/capture.md) out of a copied Studio Output log and writes it
-- for `lune run tools/trailer/series <spec.yaml> <dir> <timeline.json>`.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Moments = require("../../packages/framework/src/Moments")

local input, output = process.args[1], process.args[2]
if not input or not output then
	print("usage: lune run tools/trailer/timeline <output.log> <timeline.json>")
	process.exit(2)
end
local json, problem = Moments.fromLog(fs.readFile(input))
local timeline = json and serde.decode("json", json)
if not timeline then
	print(`{input}: {problem}`)
	process.exit(1)
end
for i, moment in timeline do
	if type(moment.t) ~= "number" or not table.find(Moments.KINDS, moment.kind) then
		print(`{input}: moment {i} is not a known kind with a time`)
		process.exit(1)
	end
end
fs.writeFile(output, serde.encode("json", timeline, true))
print(`wrote {output}: {#timeline} moments`)
