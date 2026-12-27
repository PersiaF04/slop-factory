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

	t.test("the hand points at the menu first, then the control inside the card", function()
		t.expect(Tour.target("Train", {}) == "train")
		t.expect(
			Tour.target("HatchEgg", {}) == "shop" and Tour.target("Zone", { pets = true }) == "shop"
		)
		t.expect(Tour.target("HatchEgg", { shop = true }) == "egg")
		t.expect(Tour.target("Upgrade", { shop = true }) == "upgrade")
		t.expect(Tour.target("Equip", { shop = true }) == "pets", "the wrong card open: its menu")
		t.expect(Tour.target("Equip", { pets = true }) == "pet")
		t.expect(Tour.target(nil, {}) == nil and Tour.target("Unknown", {}) == nil)
		for _, step in Tour.steps(Config) do
			t.expect(Tour.target(step.id, { shop = true, pets = true }), `{step.id} has a control`)
		end
	end)

	t.test("the hand sits under a high target and over a low one, on its centre", function()
		local high = Tour.place({ x = 100, y = 40, w = 60, h = 20 }, 400)
		t.expect(high.x == 130 and high.y == 60 and not high.down)
		local low = Tour.place({ x = 0, y = 300, w = 80, h = 80 }, 400)
		t.expect(low.x == 40 and low.y == 300 and low.down)
	end)
end
