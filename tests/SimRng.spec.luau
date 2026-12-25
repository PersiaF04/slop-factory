-- The rng economy model (#295): rolls are the income, each unfound wisp is due at its expected
-- roll count, the HUD's pity goal is never further than the pity window, and both rng sample
-- games fill their index inside the first session with no dead zone all week.
local fs = require("@lune/fs")
local Engine = require("../tools/sim/engine")
local Model = require("../tools/sim/models/rng")
local Sim = require("../tools/sim/sim")
local Spec = require("../tools/factory/spec")

local GAMES = { "wisp-rng", "sash-spirit-rng" }

local function load(slug: string): (string, any)
	local text = fs.readFile(`games/{slug}/spec.yaml`)
	return text, assert(Spec.parse(text, "rng"))
end

return function(t)
	t.test("one roll per roll.seconds, and the rarest wisp is due at 1 in N", function()
		local _, spec = load("wisp-rng")
		local state = Model.start(spec, {})
		t.expect(Model.income(state) == 1 / spec.roll.seconds)
		local due = {}
		for _, goal in Model.goals(state) do
			due[goal.name] = goal.cost
		end
		t.expect(due["find void_halo"] == 200, `Mythic 1 in 200: {due["find void_halo"]}`)
		t.expect(due["find dust_mote"] == 1000 / 600 * 2, "two Commons share their odds")
	end)

	for _, slug in GAMES do
		t.test(`{slug}: the pity goal is always within the window; a week has no breaks`, function()
			local text, spec = load(slug)
			local report = Engine.run(Model, spec, Sim.RULES, 7)
			local last, found = 0, 0
			for _, unlock in report.unlocks do
				t.expect(unlock.at - last <= spec.pity.after * spec.roll.seconds, unlock.goal)
				last = unlock.at
				found += if string.find(unlock.goal, "^find ") and unlock.at <= 1800 then 1 else 0
			end
			t.expect(found == #spec.collection.collectibles, `{found} found in the first session`)
			local _, breaks = Sim.spec(text, 7)
			t.expect(#breaks == 0, table.concat(breaks, "; "))
		end)
	end
end
