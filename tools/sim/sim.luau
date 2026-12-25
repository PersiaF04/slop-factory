-- Loads a spec, picks its template's model and runs the economy simulator against rules.json.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Engine = require("./engine")
local Pacing = require("./pacing")
local Spec = require("../factory/spec")

local Sim = {}

Sim.MODELS = {
	fighter = require("./models/fighter"),
	grow = require("./models/grow"),
	rpg = require("./models/rpg"),
	simulator = require("./models/simulator"),
	defense = require("./models/defense"),
	obby = require("./models/obby"),
	rng = require("./models/rng"),
	tame = require("./models/tame"),
	collector = require("./models/collector"),
	tycoon = require("./models/tycoon"),
}

Sim.RULES = serde.decode("json", fs.readFile("tools/sim/rules.json"))

-- The report, the curve breaks, and the engagement pacing breaks (tools/sim/pacing.luau).
function Sim.spec(text: string, days: number): (any, { string }, { string })
	local template = serde.decode("yaml", text).template
	local model = assert(Sim.MODELS[template], `no economy model for template {template}`)
	local spec, errors = Spec.parse(text, template)
	assert(spec, table.concat(errors or {}, "\n"))
	local report = Engine.run(model, spec, Sim.RULES, days)
	for _, unlock in report.unlocks do
		if string.find(unlock.goal, "^rebirth") then
			report.firstRebirth = `{math.floor(unlock.at)} s`
			break
		end
	end
	return report, Engine.breaks(report, Sim.RULES), Pacing.check(report, template, spec)
end

return Sim
