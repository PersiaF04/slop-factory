-- lune run tools/trailer/export <spec.yaml> [out]: writes out/promo/<slug>/<platform>/manifest.json
-- (default out: out/promo) naming the rendered clip files to post and their metadata.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Export = require("../export")
local Spec = require("../../factory/spec")

local input, out = process.args[1], process.args[2] or "out/promo"
if not input then
	print("usage: lune run tools/trailer/export <spec.yaml> [out]")
	process.exit(2)
end
local text = fs.readFile(input)
local spec, errors = Spec.parse(text, tostring(serde.decode("yaml", text).template))
if not spec then
	print(table.concat(errors, "\n"))
	process.exit(1)
end
-- The laugh test's survivors only, once it has run (tools/trailer/judge.luau).
local laugh = `{out}/{spec.slug}/laugh.json`
local keep = if fs.isFile(laugh) then serde.decode("json", fs.readFile(laugh)).keep else nil
for platform, posts in Export.manifests(spec, keep) do
	local dir = `{out}/{spec.slug}/{platform}`
	fs.writeDir(dir)
	fs.writeFile(
		`{dir}/manifest.json`,
		serde.encode("json", { platform = platform, posts = posts }, true)
	)
	print(`wrote {#posts} posts to {dir}/manifest.json`)
end
