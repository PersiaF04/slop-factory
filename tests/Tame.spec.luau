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

	t.test("a miss starts the cooldown; a lure is a sure tame", function()
		local data, perks = Rules.defaults(), { slots = 0, bonus = 0 }
		local fox = { id = "ember_fox", rarity = "Common" }
		t.expect(select(2, Rules.tame(Config, data, fox, 0, 100, perks)) == "missed")
		t.expect(data.cooldownUntil == 104 and Rules.rosterSize(data) == 0)
		t.expect(select(2, Rules.tame(Config, data, fox, 1, 103, perks)) == "cooling down")
		t.expect(Rules.tame(Config, data, fox, 1, 104, perks) == "c1" and data.roster.c1.bond == 0)
		Rules.grantLure(data)
		t.expect(Rules.tame(Config, data, fox, 0, 105, perks) == "c2" and data.lures == 0)
		t.expect(select(2, Rules.tame(Config, data, fox, 0, 200, perks)) == "missed", "lure spent")
	end)

	t.test("the roster caps tames; Big Den adds slots", function()
		local data = Rules.defaults()
		local newt = { id = "puddle_newt", rarity = "Common" }
		for _ = 1, Config.roster.slots do
			Rules.tame(Config, data, newt, 1, 0, { slots = 0, bonus = 0 })
		end
		data.lures = 1
		t.expect(
			select(2, Rules.tame(Config, data, newt, 1, 0, { slots = 0, bonus = 0 }))
				== "roster full"
		)
		t.expect(data.lures == 1 and data.cooldownUntil == 0, "a full roster costs nothing")
		local slots, bonus = Rules.perks(Config, function(id)
			return id == 32
		end)
		t.expect(slots == 6 and bonus == 0)
		t.expect(Rules.tame(Config, data, newt, 1, 0, { slots = slots, bonus = 0 }) == "c7")
	end)

	t.test("followers are capped and grow bond, levels and zone access", function()
		local data = Rules.defaults()
		for i = 1, 4 do
			data.roster[`c{i}`] = { id = "puddle_newt", bond = 0 }
		end
		t.expect(Rules.canEnter(Config, data, "pond") and not Rules.canEnter(Config, data, "ridge"))
		for i = 1, 3 do
			t.expect(Rules.setFollowing(Config, data, `c{i}`, true))
		end
		t.expect(not Rules.setFollowing(Config, data, "c4", true), "only three follow")
		t.expect(not Rules.setFollowing(Config, data, "c9", true), "unknown uid")
		t.expect(Rules.setFollowing(Config, data, "c3", false) and #Rules.followers(data) == 2)
		Rules.bondTick(Config, data, 50)
		t.expect(data.roster.c1.bond == 50 and data.roster.c3.bond == 0)
		t.expect(Rules.level(Config, 0) == 1 and Rules.level(Config, 50) == 2)
		t.expect(Rules.level(Config, 1e6) == Config.bond.maxLevel)
		t.expect(Rules.canEnter(Config, data, "ridge") and not Rules.canEnter(Config, data, "moon"))
	end)

	t.test("zones sit apart, wider than their spawn area", function()
		t.expect(
			Rules.zoneOrigin(1)[1] == 0 and Rules.zoneOrigin(2)[1] - Rules.zoneOrigin(1)[1] > 80
		)
		t.expect(Rules.REACH > 0 and Rules.REACH < 30)
	end)

	t.test("followers walk behind the player in distinct spots", function()
		local seen = {}
		for n = 1, 6 do
			local o = Rules.followOffset(n)
			local key = `{o[1]},{o[3]}`
			t.expect(o[3] > 0 and not seen[key], `follower {n} at {key}`)
			seen[key] = true
		end
		t.expect(Rules.SYNC_EVERY >= 1)
	end)

	t.test("roster labels show name, level and following", function()
		local fox = { id = "ember_fox", bond = 60, following = true }
		t.expect(Rules.rosterLabel(Config, fox) == "Ember Fox Lv 2 (following)")
		t.expect(Rules.rosterLabel(Config, { id = "gone", bond = 0 }) == "gone Lv 1")
	end)
end
