-- lune run tools/dashboard <export.json> <out.html>
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Render = require("./render")

local input, output = process.args[1], process.args[2]
if not input or not output then
	print("usage: lune run tools/dashboard <export.json> <out.html>")
	process.exit(2)
end
fs.writeFile(output, Render.html(serde.decode("json", fs.readFile(input))))
print(`wrote {output}`)
