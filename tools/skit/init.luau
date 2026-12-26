-- lune run tools/skit <skit.yaml>: validate a shot list. Later parts add `voices`
-- (ElevenLabs with-timestamps) and `track` (viseme keyframes) commands.
local process = require("@lune/process")

local Shotlist = require("./shotlist")

local input = process.args[1]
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
