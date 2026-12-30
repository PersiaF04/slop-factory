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

-- The pacing table (#793): when each zone the run bought opened, as { zone, at (seconds of play),
-- day (play day, rules.player sessions a day) } in purchase order. Models name zone goals
-- `zone <id>`.
function Sim.zones(report: any): { any }
	local player, rows = Sim.RULES.player, {}
	local day = player.sessionsPerDay * player.sessionMinutes * 60
	for _, unlock in report.unlocks do
		local zone = string.match(unlock.goal, "^zone (.+)$")
		if zone then
			table.insert(rows, { zone = zone, at = unlock.at, day = unlock.at // day + 1 })
		end
	end
	return rows
end

-- Spec runs are pure: the same text over the same days always gives the same report, and the
-- scorecard plus the curve and pacing gates each score every golden game a run — memoize so
-- each (text, days) pays the engine once (#1756).
local specCache: { [string]: { any } } = {}

-- The report, the curve breaks, and the engagement pacing breaks (tools/sim/pacing.luau).
function Sim.spec(text: string, days: number): (any, { string }, { string })
	local key = `{days}\0{text}`
	local hit = specCache[key]
	if hit then
		return hit[1], hit[2], hit[3]
	end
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
	-- The first minute (#888): when the run bought its first upgrade and hatched its first egg.
	local firstEgg = (spec :: any).egg
	for _, unlock in report.unlocks do
		if spec.upgrade and unlock.goal == `{spec.upgrade.name} 1` then
			report.firstUpgrade = report.firstUpgrade or unlock.at
		elseif firstEgg and unlock.goal == firstEgg.name then
			report.firstHatch = report.firstHatch or unlock.at
		end
	end
	local out = { report, Engine.breaks(report, Sim.RULES), Pacing.check(report, template, spec) }
	specCache[key] = out
	return out[1], out[2], out[3]
end

return Sim
