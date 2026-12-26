-- The first hatch inside 45 s (#888), through the real purchase path: Rules.hatch with
-- Rules.rollCost charges egg.first once, counts data.hatched, and charges the full price after
-- (even with an emptied inventory); a failed hatch counts nothing; a chosen pet pays in full;
-- Auto Hatch sees the cheap price too.
local Collectibles = require("../packages/framework/src/Collectibles")
local Economy = require("../packages/framework/src/Economy")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/simulator/src/shared/Rules")
local Spec = require("../tools/factory/spec")
local fs = require("@lune/fs")

local spec = Spec.parse(fs.readFile("games/kite-rush/spec.yaml"), "simulator")
local egg = Rules.eggs(spec)[1]

local function setup(breeze: number): (any, any, any)
	local economy = Economy.new(spec.currencies)
	local inventory = Inventory.new({
		collection = Collectibles.new(spec.collection),
		capacity = spec.inventory.capacity,
		slots = function()
			return spec.inventory.slots
		end,
	})
	local data = Rules.defaults(spec)
	data.currencies.Breeze = breeze
	return economy, inventory, data
end
local function roll(): string
	return "puff_sprite"
end

return function(t)
	t.test("the first roll costs egg.first, then the full price, even emptied", function()
		local economy, inventory, data = setup(39)
		local cost = Rules.rollCost(spec, egg, data, nil)
		t.expect(cost == 40, `first price {cost}`)
		t.expect(not Rules.hatch(spec, economy, inventory, nil, data, roll, cost), "39 is short")
		t.expect((data.hatched or 0) == 0, "a failed hatch counts nothing")
		data.currencies.Breeze = 40
		local uid = Rules.hatch(spec, economy, inventory, nil, data, roll, cost)
		t.expect(uid and data.currencies.Breeze == 0 and data.hatched == 1, "40 spent, counted")
		inventory:remove(data, uid)
		t.expect(Rules.rollCost(spec, egg, data, nil) == egg.cost, "full price after, emptied")
	end)

	t.test("a chosen pet is priced from the full egg cost", function()
		local _, _, data = setup(0)
		t.expect(Rules.rollCost(spec, egg, data, "puff_sprite") == egg.cost)
	end)

	t.test("Auto Hatch hatches the cheap first egg, then stops when short", function()
		local _, _, data = setup(40)
		t.expect(Rules.autoHatch(spec, data, egg.id, true, 10, false) == "hatch", "40 is enough")
		data.hatched = 1
		t.expect(Rules.autoHatch(spec, data, egg.id, true, 10, false) == "stop", "then 500 is due")
	end)
end
