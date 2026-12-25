-- lune run tools/trailer/footage <spec.yaml> [allow-missing]: lists every clip slot the
-- promo series and the trailer need, found or missing in games/<slug>/captures/, and exits 1
-- when any is missing (unless allow-missing, for CI; the bare word, see tools/args.luau).
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Captures = require("../captures")
local Clips = require("../clips")
local Plan = require("../plan")
local Spec = require("../../factory/spec")

local input = process.args[1]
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
local plans = { Plan.build(spec) }
for n, clip in Clips.build(spec) do
	for _, variant in Clips.variants(spec, clip, n) do
		table.insert(plans, variant.plan)
	end
end
local missing = {}
for _, slot in Captures.slots(plans) do
	local path = Captures.path(spec.slug, slot)
	local found = fs.isFile(path)
	if not found then
		table.insert(missing, slot)
	end
	print(`{if found then "found  " else "missing"} {path}`)
end
if
	#missing > 0
	and not table.find(process.args, "allow-missing")
	and not table.find(process.args, "--allow-missing")
then
	print(`{#missing} slots missing: record them (docs/capture.md)`)
	process.exit(1)
end
