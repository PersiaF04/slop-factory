-- lune run tools/trailer/footage <spec.yaml> [captures root] [allow-missing]: lists every footage
-- slot the trailer and the clip series need (#329), found or missing, at
-- games/<slug>/captures/<slot>.mp4 (or under the given root). Exits 1 when any slot is missing,
-- unless `allow-missing` (or `--allow-missing`, which lune may swallow) is passed, as CI does.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Captures = require("./captures")
local Clips = require("./clips")
local Plan = require("./plan")
local Spec = require("../factory/spec")

local positional, allowMissing = {}, false
for _, arg in process.args do
	if arg == "allow-missing" or arg == "--allow-missing" then
		allowMissing = true
	else
		table.insert(positional, arg)
	end
end
local input, root = positional[1], positional[2]
if not input then
	print("usage: lune run tools/trailer/footage <spec.yaml> [captures root] [allow-missing]")
	process.exit(2)
end
local text = fs.readFile(input)
local raw = serde.decode("yaml", text)
local spec, errors = Spec.parse(text, tostring(raw.template))
if not spec then
	print(table.concat(errors, "\n"))
	process.exit(1)
end

-- The trailer's plan first, then every clip variant of the series.
local plans = { Plan.build(raw) }
for n, clip in Clips.build(spec) do
	for _, variant in Clips.variants(spec, clip, n) do
		table.insert(plans, variant.plan)
	end
end

local missing = 0
for _, slot in Captures.slots(plans) do
	local path = Captures.path(spec.slug, slot, root)
	local found = fs.isFile(path)
	missing += if found then 0 else 1
	print(`{if found then "found  " else "missing"}  {slot}  {path}`)
end
if missing > 0 then
	print(`{missing} slot(s) missing: those shots render on the gradient`)
	process.exit(if allowMissing then 0 else 1)
end
print("all footage found")
