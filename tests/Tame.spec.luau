local Catalogue = require("../packages/framework/src/Catalogue")
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/tame/src/shared/Config")
local Rules = require("../templates/tame/src/shared/Rules")

return function(t)
	t.test("each zone spawns only its own creatures, weighted by rarity", function()
		Collectibles.new(Config.collection)
		Catalogue.new(Config.monetization, {})
		local pond = Collectibles.new(Rules.zoneSpec(Config, "pond"))
		t.expect(#pond.rarities == 2 and pond.totalWeight == 95, "pond has no Legendary")
		local ridge = Collectibles.new(Rules.zoneSpec(Config, "ridge"))
		math.randomseed(3)
		local counts = {}
		for _ = 1, 10000 do
			local creature = Collectibles.roll(ridge, math.random)
			t.expect(creature.zone == "ridge", `{creature.id} is not a ridge creature`)
			counts[creature.rarity] = (counts[creature.rarity] or 0) + 1
		end
		t.expect(math.abs(counts.Common - 7000) < 300 and math.abs(counts.Legendary - 500) < 100)
		local sources = Rules.rollSources(Config)
		t.expect(#sources == 2 and sources[1].name == "Glimmer Pond" and not sources[2].paid)
	end)

	t.test("the meter sweeps up and down once per period", function()
		t.expect(Rules.meter(Config, 0) == 0 and Rules.meter(Config, 1) == 1)
		t.expect(Rules.meter(Config, 0.5) == 0.5 and Rules.meter(Config, 1.5) == 0.5)
		t.expect(Rules.meter(Config, 2) == 0 and Rules.meter(Config, 3) == 1)
	end)

	t.test("tame odds per rarity match the window, and the pass widens it", function()
		for rarity, window in Config.taming.windows do
			local wins, steps = 0, 2000
			for i = 0, steps - 1 do
				if Rules.stops(Config, rarity, i / steps * Config.taming.period, 0) then
					wins += 1
				end
			end
			t.expect(math.abs(wins / steps - window) < 0.01, `{rarity}: {wins / steps}`)
		end
		t.expect(
			Rules.window(Config, "Rare", 0.5) == 0.375 and Rules.window(Config, "Common", 9) == 1
		)
		t.expect(not Rules.stops(Config, "Mythic", 1, 0), "unknown rarity never tames")
		t.expect(
			Rules.stops(Config, "Legendary", 1, 0) and not Rules.stops(Config, "Legendary", 0.8, 0)
		)
	end)
end
