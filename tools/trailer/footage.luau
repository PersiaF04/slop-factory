-- lune run tools/trailer/footage <spec.yaml> [allow-missing]: lists every footage slot the trailer
-- and the promo series need as found or missing under games/<slug>/captures/<slot>.mp4, and
-- exits 1 when any is missing (allow-missing exits 0, for CI; lune eats a bare `--allow-missing`
-- unless it follows `--`, see tools/args.luau).
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Captures = require("./captures")
local Clips = require("./clips")
local Plan = require("./plan")
local Spec = require("../factory/spec")

local input, allow = nil, false
for _, arg in process.args do
	if arg == "allow-missing" or arg == "--allow-missing" then
		allow = true
	else
		input = arg
	end
end
if not input then
	print("usage: lune run tools/trailer/footage <spec.yaml> [allow-missing]")
	process.exit(2)
end
local text = fs.readFile(input)
local spec, errors = Spec.parse(text, tostring(serde.decode("yaml", text).template))
if not spec then
	print(table.concat(errors, "\n"))
	process.exit(1)
end
local plans: { any } = { Plan.build(spec) }
for _, clip in Clips.build(spec) do
	table.insert(plans, clip.plan)
end
local slots = Captures.slots(plans)
local found, missing = Captures.find(spec.slug, slots)
for _, slot in slots do
	print(`{if found[slot] then "found" else "missing"} {slot}`)
end
print(`{#slots - #missing}/{#slots} slots in {Captures.dir(spec.slug)}`)
if #missing > 0 and not allow then
	process.exit(1)
end
