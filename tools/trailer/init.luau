-- lune run tools/trailer <spec.yaml> <props.json>: writes the trailer plan the Remotion
-- composition in tools/trailer renders. With ELEVENLABS_API_KEY set it also writes the
-- voice-over and SFX into tools/trailer/public/ and names them in the plan. Footage found in
-- games/<slug>/captures/<slot>.mp4 is copied there too and plays behind its shots.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Audio = require("./audio")
local Captures = require("./captures")
local Plan = require("./plan")

local input, output = process.args[1], process.args[2]
if not input or not output then
	print("usage: lune run tools/trailer <spec.yaml> <props.json>")
	process.exit(2)
end
local spec = serde.decode("yaml", fs.readFile(input))
local plan: any = Plan.build(spec)
local missing = if spec.slug then Captures.attach({ plan }, spec.slug) else Captures.slots({ plan })
if #missing > 0 then
	print(`no footage for {table.concat(missing, ", ")}: those shots render on the gradient`)
end
local sound = Audio.make(plan, process.env, net.request)
if sound then
	fs.writeDir("tools/trailer/public")
	for name, bytes in sound.files do
		fs.writeFile(`tools/trailer/public/{name}`, bytes)
	end
	plan.audio = sound.audio
else
	print("ELEVENLABS_API_KEY not set: the trailer renders silent")
end
fs.writeFile(output, serde.encode("json", plan, true))
print(`wrote {output}`)
