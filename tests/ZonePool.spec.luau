-- Generated egg and critter pools per zone tier (#1756): a tier is a landmark band, its egg is
-- named for and keyed to the landmark, hatches its biome's and tint's critters, and costs,
-- lucks and powers up with the tier, finite and deterministic all the way down.
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../games/kite-rush/Config")
local Rules = require("../templates/simulator/src/shared/Rules")
local ZoneGen = require("../templates/simulator/src/shared/ZoneGen")
local ZonePool = require("../templates/simulator/src/shared/ZonePool")

local LAST = #Config.zones
local E = ZoneGen.EPISODE

return function(t)
	t.test("zone pool: tiers are the landmark bands past the spec", function()
		t.expect(ZonePool.tier(Config, LAST) == 0 and ZonePool.egg(Config, LAST) == nil, "spec")
		t.expect(ZonePool.pool(Config, 1) == nil, "a spec zone keeps its own egg")
		local first = ZonePool.tier(Config, LAST + 1)
		t.expect(first == 1, `the first generated zone is tier 1, not {first}`)
		for n = LAST + 1, LAST + 40 do
			local egg = ZonePool.egg(Config, n) :: any
			local landmark = ZoneGen.zone(Config, ((n - 1) // E + 1) * E) :: any
			t.expect(landmark.landmark and egg.id == landmark.id, `{n}: keyed to its landmark`)
			t.expect(egg.name == string.format(ZonePool.TEXT.egg, landmark.name), "its name")
			local next = ZonePool.egg(Config, n + 1) :: any
			local same = (n % E ~= 0) == (next.id == egg.id)
			t.expect(same and next.tier == egg.tier + (if n % E == 0 then 1 else 0), `{n}: band`)
		end
	end)

	t.test("zone pool: a tier hatches its biome's and its tint's critters", function()
		for n = LAST + 1, LAST + 40, E do
			local egg, pool = ZonePool.egg(Config, n) :: any, ZonePool.pool(Config, n) :: any
			local want, count = {}, 0
			for _, from in { egg.biome, egg.tint } do
				for _, item in Rules.eggPool(Config, from).collectibles do
					count += if want[item.id] then 0 else 1
					want[item.id] = item
				end
			end
			t.expect(#pool.collectibles == count, `{n}: every critter once`)
			for _, item in pool.collectibles do
				local base = want[item.id]
				t.expect(base and not item.exclusive, `{n}: {item.id} from its biome or tint`)
				t.expect(math.abs(item.power - base.bonus * (1 + ZonePool.POWER * egg.tier)) < 1e-9)
			end
			Collectibles.new(pool) -- the shape the server's hatchers build from
		end
	end)

	t.test("zone pool: deeper tiers cost and luck more, finite to the last", function()
		local before = ZonePool.egg(Config, LAST + 1) :: any
		for n = LAST + 1 + E, ZoneGen.MAX, E do
			local egg = ZonePool.egg(Config, n) :: any
			t.expect(egg.cost >= before.cost and egg.cost <= ZoneGen.CAP, `{n}: dearer, finite`)
			t.expect(egg.luck >= before.luck and egg.luck <= ZonePool.LUCK.max, `{n}: luck`)
			t.expect(egg.tier == before.tier + 1, `{n}: one tier on`)
			before = egg
		end
		local a, b = ZonePool.pool(Config, LAST + 9) :: any, ZonePool.pool(Config, LAST + 9) :: any
		t.expect(
			#a.collectibles == #b.collectibles and a.collectibles[1].id == b.collectibles[1].id
		)
	end)
end
