-- lune run tools/trailer/series <spec.yaml> <dir> [timeline.json]: validates the spec, then writes one
-- Remotion props file per clip variant of its promo series (<dir>/<id>-a.json, -b, -c) and
-- <dir>/index.json. With a capture timeline (Moments), moment shots start at the real moment.
-- Footage found in games/<slug>/captures/<slot>.mp4 is copied into tools/trailer/public/ and
-- plays behind its shots. With ELEVENLABS_API_KEY set, each clip also gets its own voice-over in tools/trailer/public/.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Audio = require("../audio")
local Captures = require("../captures")
local Clips = require("../clips")
local Spec = require("../../factory/spec")

local input, dir, capture = process.args[1], process.args[2], process.args[3]
if not input or not dir then
	print("usage: lune run tools/trailer/series <spec.yaml> <dir> [timeline.json]")
	process.exit(2)
end
local text = fs.readFile(input)
local spec, errors = Spec.parse(text, tostring(serde.decode("yaml", text).template))
if not spec then
	print(table.concat(errors, "\n"))
	process.exit(1)
end
fs.writeDir(dir)
local timeline = if capture then serde.decode("json", fs.readFile(capture)) else nil
local clips = {}
for n, clip in Clips.build(spec) do
	for _, variant in Clips.variants(spec, clip, n) do
		-- A capture run's timeline (Moments) lines each moment shot up with the real footage.
		table.insert(clips, if timeline then Clips.cue(variant, timeline) else variant)
	end
end
local plans = {}
for _, clip in clips do
	table.insert(plans, clip.plan)
end
local missing = Captures.attach(plans, spec.slug)
if #missing > 0 then
	print(`no footage for {table.concat(missing, ", ")}: those shots render on the gradient`)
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
