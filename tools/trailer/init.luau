-- lune run tools/trailer <spec.yaml> <props.json>: writes the trailer plan the Remotion
-- composition in tools/trailer renders.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Plan = require("./plan")

local input, output = process.args[1], process.args[2]
if not input or not output then
	print("usage: lune run tools/trailer <spec.yaml> <props.json>")
	process.exit(2)
end
fs.writeFile(
	output,
	serde.encode("json", Plan.build(serde.decode("yaml", fs.readFile(input))), true)
)
print(`wrote {output}`)
