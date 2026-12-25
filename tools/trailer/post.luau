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
for _, post in Export.manifests(spec).shorts do
	local path = `{dir}/{post.file}`
	if not fs.isFile(path) then
		continue
	end
	if youtube then
		print(
			`posted {post.file}: https://youtube.com/shorts/{youtube.upload(post, fs.readFile(path))}`
		)
	else
		print(`dry run: would post {post.file} as "{post.title}"`)
	end
end
