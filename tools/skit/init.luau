-- lune run tools/skit <skit.yaml>: validate a shot list.
-- lune run tools/skit edit <footage> <voices> [out]: every Kite Rush skit to <out>/<id>.mp4
--   (default build/skit-mp4); folder layout in docs/promote.md#skits.
-- lune run tools/skit voices <skit.yaml> [dir]: each shot's mp3 + character timings
--   into dir (default build/skit/<id>); needs ELEVENLABS_API_KEY, or --fixture for
--   deterministic timings with no audio.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")

local Shotlist = require("./shotlist")
local Voices = require("./voices")

local command = process.args[1]
if command == "edit" then
	local footage, voices, out = process.args[2], process.args[3], process.args[4]
	if not footage or not voices then
		print("usage: lune run tools/skit edit <footage> <voices> [out dir]")
		process.exit(2)
	end
	process.exit(require("./render").run(footage, voices, out or "build/skit-mp4", "kite-rush"))
end
if command == "voices" then
	local input, dir = process.args[2], process.args[3]
	if not input then
		print("usage: lune run tools/skit voices <skit.yaml> [dir]")
		process.exit(2)
	end
	local skit, errors = Shotlist.load(input)
	if not skit then
		for _, err in errors do
			print(`fail {err}`)
		end
		process.exit(1)
	end
	dir = dir or `build/skit/{skit.id}`
	fs.writeDir(dir)
	local client = nil
	local key = process.env.ELEVENLABS_API_KEY
	if key and key ~= "" then
		client = require("../factory/assets/elevenlabs").new(key, net.request)
	else
		print("no ELEVENLABS_API_KEY: fixture timings only, no mp3")
	end
	local tracks = Voices.render(skit, client, function(path, bytes)
		fs.writeFile(`{dir}/{path}`, bytes)
	end)
	fs.writeFile(`{dir}/tracks.json`, Voices.encode(tracks))
	print(`ok {skit.id}: {#tracks} tracks in {dir}`)
	process.exit(0)
end

local input = command
if not input then
	print("usage: lune run tools/skit <skit.yaml>")
	process.exit(2)
end

local skit, errors = Shotlist.load(input)
if not skit then
	for _, err in errors do
		print(`fail {err}`)
	end
	process.exit(1)
end
print(`ok {skit.id}: {#skit.actors} actors, {#skit.shots} shots, {skit.aspect}`)
