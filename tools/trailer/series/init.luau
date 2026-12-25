-- lune run tools/trailer/series <spec.yaml> <dir>: validates the spec, then writes one
-- Remotion props file per clip variant of its promo series (<dir>/<id>-a.json, -b, -c) and
-- <dir>/index.json.
-- With ELEVENLABS_API_KEY set, each clip also gets its own voice-over in tools/trailer/public/.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Audio = require("../audio")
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
local clips = {}
for n, clip in Clips.build(spec) do
	for _, variant in Clips.variants(spec, clip, n) do
		table.insert(clips, variant)
	end
end
local files, audio = Audio.series(clips, process.env, net.request, spec.style)
if files and audio then
	fs.writeDir("tools/trailer/public")
	for name, bytes in files do
		fs.writeFile(`tools/trailer/public/{name}`, bytes)
	end
	for _, clip in clips do
		(clip.plan :: any).audio = audio[clip.id]
	end
else
	print("ELEVENLABS_API_KEY not set: the clips render silent")
end
local index = {}
for _, clip in clips do
	fs.writeFile(`{dir}/{clip.id}.json`, serde.encode("json", clip.plan, true))
	table.insert(index, { id = clip.id, format = clip.format })
end
fs.writeFile(`{dir}/index.json`, serde.encode("json", index, true))
print(`wrote {#index} clips to {dir}`)
