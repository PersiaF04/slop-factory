local fs = require("@lune/fs")
local Engine = require("./engine")
local Spec = require("../factory/spec")
local Base = require("./models/simulator")
local Sim = require("./sim")
local function run(spec, up)
	local M = {}
	function M.start(config, player) local s = Base.start(config, player); s.level = 0; return s end
	function M.income(s) return Base.income(s) * (1 + (up and up.step or 0) * s.level) end
	function M.goals(s)
		local goals = Base.goals(s)
		if up then
			for _, goal in goals do
				if goal.rebirth then local buy = goal.buy; goal.buy = function(x) buy(x); x.level = 0 end end
			end
			table.insert(goals, { name = `upgrade {s.level + 1}`, cost = math.floor(up.cost * up.growth ^ s.level), buy = function(x) x.level += 1 end })
		end
		return goals
	end
	local report = Engine.run(M, spec, Sim.RULES, 7)
	return Engine.breaks(report, Sim.RULES), report
end
local text = fs.readFile("games/kite-rush/spec.yaml")
for _, c in { {1.15,0.5,20000,1.2,0.2}, {1.15,0.5,30000,1.2,0.2}, {1.2,0.5,30000,1.2,0.2}, {1.15,0.75,30000,1.2,0.2}, {1.15,0.5,30000,1.25,0.25} } do
	local spec = Spec.parse(text, "simulator")
	spec.rebirth.growth, spec.rebirth.bonusPerRebirth, spec.rebirth.baseCost = c[1], c[2], c[3]
	local breaks, report = run(spec, { cost = 25, growth = c[4], step = c[5] })
	local first, maxWait, early = nil, 0, 0
	for _, u in report.unlocks do
		if not first and string.find(u.goal, "^rebirth") then first = math.floor(u.at) end
		if u.at < 300 then early += 1 end
	end
	local prev = 0
	for _, u in report.unlocks do maxWait = math.max(maxWait, u.at - prev); prev = u.at end
	print(`{table.concat(c, "/")}: breaks {#breaks}, first rebirth {first}s, buys in 5 min {early}, longest gap {math.floor(maxWait)}s, rebirths?`)
end
