local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Rank = require("../tools/factory/ideas/rank")

local TRENDS = serde.decode("yaml", fs.readFile("tests/fixtures/ideas/trends.yaml"))
local REPORT = serde.decode("json", fs.readFile("tests/fixtures/ideas/report.json"))
local TEMPLATES =
	{ ["moonpetal-patch"] = "grow", ["tame-a-glimmer"] = "tame", ["moss-mill"] = "tycoon" }

local function order(picks: { Rank.Pick }): string
	local names = {}
	for _, pick in picks do
		table.insert(names, `{pick.template}:{pick.score}`)
	end
	return table.concat(names, " ")
end

return function(t)
	t.test("rising formats rank alone before the job has run", function()
		local picks = Rank.pick(TRENDS, nil, TEMPLATES)
		t.expect(order(picks) == "grow:0.6 tame:0.5 tycoon:0.3", order(picks))
	end)

	t.test("keep verdicts lift a template and kills sink it", function()
		local picks = Rank.pick(TRENDS, REPORT, TEMPLATES)
		t.expect(order(picks) == "tame:0.75 grow:0.35 tycoon:0.3", order(picks))
		t.expect(picks[1].hooks[1].mechanic == TRENDS.hooks[2].mechanic)
	end)

	t.test("no hook, no draft; unranked hooks are ignored", function()
		for _, pick in Rank.pick(TRENDS, REPORT, TEMPLATES) do
			t.expect(pick.template ~= "obby" and pick.template ~= "simulator", pick.template)
		end
	end)

	t.test("equal scores break ties by template name, so output is stable", function()
		local trends = {
			formats = { { template = "tycoon", rising = 0.5 }, { template = "grow", rising = 0.5 } },
			hooks = {
				{ template = "tycoon", mechanic = "x" },
				{ template = "grow", mechanic = "y" },
			},
		}
		t.expect(order(Rank.pick(trends, nil, {})) == "grow:0.5 tycoon:0.5")
	end)
end
