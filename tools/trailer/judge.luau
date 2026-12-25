-- lune run tools/trailer/judge <spec.yaml> [out]: runs the laugh test (tools/trailer/laugh.luau)
-- on the spec's clip series and writes <out>/<slug>/laugh.json (default out: out/promo) with
-- the scores, the kept and cut clip ids and `viewer: "pending"`. The export then drops cut
-- clips, and `post` stays a dry run until a viewer sets `viewer` to "approved".
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Clips = require("./clips")
local Laugh = require("./laugh")
local Spec = require("../factory/spec")

local input, out = process.args[1], process.args[2] or "out/promo"
if not input then
	print("usage: lune run tools/trailer/judge <spec.yaml> [out]")
	process.exit(2)
end
local text = fs.readFile(input)
local spec, errors = Spec.parse(text, tostring(serde.decode("yaml", text).template))
if not spec then
	print(table.concat(errors, "\n"))
	process.exit(1)
end
local clips = Clips.build(spec)
local scores = Laugh.judge(spec, clips, process.env, net.request)
if not scores then
	print("ANTHROPIC_API_KEY not set: no laugh test, nothing cut")
	process.exit(0)
end
local result = Laugh.cut(clips, scores)
result.scores = scores
fs.writeDir(`{out}/{spec.slug}`)
fs.writeFile(`{out}/{spec.slug}/laugh.json`, serde.encode("json", result, true))
print(`kept {#result.keep}, cut {#result.cut}; a viewer must approve {out}/{spec.slug}/laugh.json`)
