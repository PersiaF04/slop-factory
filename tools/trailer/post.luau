-- lune run tools/trailer/post <spec.yaml> <videos dir>: posts the series' Shorts (the shorts
-- manifest's files found in the folder) to YouTube. Dry-run, listing what it would post, unless
-- the YouTube secrets are set (tools/trailer/youtube.luau). TikTok and Instagram come later.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Export = require("./export")
local Spec = require("../factory/spec")
local YouTube = require("./youtube")

local input, dir = process.args[1], process.args[2]
if not input or not dir then
	print("usage: lune run tools/trailer/post <spec.yaml> <videos dir>")
	process.exit(2)
end
local text = fs.readFile(input)
local spec, errors = Spec.parse(text, tostring(serde.decode("yaml", text).template))
if not spec then
	print(table.concat(errors, "\n"))
	process.exit(1)
end
local youtube = YouTube.new(process.env, net.request)
-- After a laugh test only its survivors post, and only once a real viewer has approved them.
local path = `out/promo/{spec.slug}/laugh.json`
local laugh = if fs.isFile(path) then serde.decode("json", fs.readFile(path)) else nil
if youtube and laugh and laugh.viewer ~= "approved" then
	print(`{path} is waiting for a viewer: dry run only`)
	youtube = nil
end
local found = 0
for _, post in Export.manifests(spec, laugh and laugh.keep).shorts do
	local video = `{dir}/{post.file}`
	if not fs.isFile(video) then
		continue
	end
	found += 1
	local problems = Export.compliance(post, spec.promo.paid == true)
	if #problems > 0 then
		print(`refused: {table.concat(problems, "; ")}`)
		process.exit(1)
	end
	if youtube then
		print(
			`posted {post.file}: https://youtube.com/shorts/{youtube.upload(
				post,
				fs.readFile(video)
			)}`
		)
	else
		print(`dry run: would post {post.file} as "{post.title}"`)
	end
end
if found == 0 then
	print(`no rendered videos in {dir}`)
	process.exit(1)
end
