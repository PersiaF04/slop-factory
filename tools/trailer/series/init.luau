-- lune run tools/trailer/series <spec.yaml> <dir>: validates the spec, then writes one
-- Remotion props file per clip of its promo series (<dir>/<id>.json) and <dir>/index.json.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Clips = require("../clips")
local Spec = require("../../factory/spec")

local input, dir = process.args[1], process.args[2]
if not input or not dir then
	print("usage: lune run tools/trailer/series <spec.yaml> <dir>")
	process.exit(2)
end
local text = fs.readFile(input)
local spec, errors = Spec.parse(text, tostring(serde.decode("yaml", text).template))
if not spec then
	print(table.concat(errors, "\n"))
	process.exit(1)
end
fs.writeDir(dir)
local index = {}
for _, clip in Clips.build(spec) do
	fs.writeFile(`{dir}/{clip.id}.json`, serde.encode("json", clip.plan, true))
	table.insert(index, { id = clip.id, format = clip.format })
end
fs.writeFile(`{dir}/index.json`, serde.encode("json", index, true))
print(`wrote {#index} clips to {dir}`)
