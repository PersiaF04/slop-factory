-- lune run tools/trailer/thumbs <spec.yaml> <captures dir> <out dir>: copies the captures into
-- tools/trailer/public/ and writes one props file per thumbnail (out/thumb-N.json) for
-- `npm run still -- <out/thumb-N.png> --props=<out/thumb-N.json>`.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Thumbnails = require("./thumbnails")

local input, captures, out = process.args[1], process.args[2], process.args[3]
if not input or not captures or not out then
	print("usage: lune run tools/trailer/thumbs <spec.yaml> <captures dir> <out dir>")
	process.exit(2)
end
local thumbs = Thumbnails.plan(serde.decode("yaml", fs.readFile(input)), fs.readDir(captures))
fs.writeDir("tools/trailer/public")
fs.writeDir(out)
for _, thumb in thumbs do
	fs.copy(`{captures}/{thumb.capture}`, `tools/trailer/public/{thumb.capture}`, true)
	local props = string.gsub(thumb.file, "%.png$", ".json")
	fs.writeFile(`{out}/{props}`, serde.encode("json", thumb, true))
end
print(`wrote {#thumbs} thumbnail plans to {out}`)
