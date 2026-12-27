-- The first-time tour's steps (#1213): train, upgrade, hatch, equip, the first paid zone, and
-- the catch-up that never asks for a step the save shows done.
local Config = require("../games/kite-rush/Config")
local Tour = require("../templates/simulator/src/shared/Tour")
local Onboarding = require("../packages/framework/src/Onboarding")

return function(t)
	t.test("the steps run train, upgrade, hatch, equip, then the first paid zone", function()
		local ids = {}
		for _, step in Tour.steps(Config) do
			table.insert(ids, step.id)
			t.expect(not string.find(step.hint, "%%"), `{step.id} hint is fully formatted`)
		end
		t.expect(table.concat(ids, " ") == "Train Upgrade HatchEgg Equip Zone")
		local zone = assert(Tour.firstZone(Config))
		t.expect(zone.cost > 0 and string.find(Tour.steps(Config)[5].hint, zone.name, 1, true))
		local free = { zones = { { id = "a", name = "A", cost = 0 } }, train = Config.train }
		free.upgrade = Config.upgrade
		t.expect(#Tour.steps(free) == 4, "no paid zone: no zone step")
		t.expect(Tour.nextGoal(free) == nil, "no paid zone left to aim for: no goal")
		local second = assert(Tour.firstZone(Config, 2), "Kite Rush has two paid zones")
		t.expect(Tour.nextGoal(Config) == `Unlock {second.name}`, "never the zone just bought")
	end)

	t.test("the save catches the tour up, in order, without repeating a step", function()
		local zone = assert(Tour.firstZone(Config))
		t.expect(#Tour.reached(Config, { zones = {} }, 0) == 0, "a fresh save has done nothing")
		local all = Tour.reached(Config, { hatched = 2, zones = { [zone.id] = true } }, 1)
		t.expect(table.concat(all, " ") == "HatchEgg Equip Zone")
		local early = Tour.reached(Config, { upgrade = 1, zones = {} }, 0)
		t.expect(table.concat(early, " ") == "Upgrade", "an upgrade bought before Train counts")
		local flow = Onboarding.new({ steps = Tour.steps(Config), nextGoal = "x" }, {
			analytics = { custom = function() end, onboarding = function() end },
			grant = function() end,
		})
		flow.start("p", false)
		flow.did("p", "Train")
		for _, id in all do
			flow.did("p", id)
		end
		t.expect(flow.view("p").step == "Upgrade", "an early hatch waits for the upgrade")
		flow.did("p", early[1])
		for _, id in all do
			flow.did("p", id)
		end
		t.expect(flow.view("p").done and flow.progress("p") == 6, "then it all catches up")
	end)
end
