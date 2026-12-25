local Catalogue = require("../packages/framework/src/Catalogue")
local Combat = require("../templates/rpg/src/shared/Combat")
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/rpg/src/shared/Config")
local Dungeon = require("../templates/rpg/src/shared/Dungeon")
local Odds = require("../packages/framework/src/Odds")
local Rules = require("../templates/rpg/src/shared/Rules")

local KEEP = Config.dungeons[1]

return function(t)
	t.test("dungeon runs are free on a cooldown, or cost a key", function()
		local data = Rules.defaults()
		t.expect(select(2, Dungeon.enter(Config, data, "hollow_keep", 0)) == "level")
		data.level = 3
		t.expect(select(2, Dungeon.enter(Config, data, "hollow_keep", 100)) == "free")
		t.expect(select(2, Dungeon.enter(Config, data, "hollow_keep", 699)) == "cooldown")
		t.expect(Dungeon.grantKey(data) and data.keys == 1)
		t.expect(
			select(2, Dungeon.enter(Config, data, "hollow_keep", 699)) == "key" and data.keys == 0
		)
		t.expect(select(2, Dungeon.enter(Config, data, "hollow_keep", 700)) == "free")
		t.expect(select(2, Dungeon.enter(Config, data, "nowhere", 9999)) == "unknown")
	end)

	t.test("the boss chest only holds its tier or better", function()
		local pool = Collectibles.new(Dungeon.chestSpec(Config, KEEP))
		t.expect(pool.byId.ash_blade == nil and pool.byId.sunforged_plate ~= nil)
		math.randomseed(3)
		local loot = Dungeon.chest(KEEP, function()
			return Odds.roll(pool, 1, math.random)
		end)
		t.expect(#loot == 2 and loot[1].rarity ~= "Common" and loot[2].rarity ~= "Common")
		local plate = pool.byId.sunforged_plate
		t.expect(Dungeon.chest(KEEP, error, plate)[2] == plate, "restricted key runs never roll")
		t.expect(pool.byId[KEEP.chest.guaranteed], "the guaranteed item is in the chest")
		t.expect(Combat.spawn(Config, KEEP.boss).health == 900, "the boss is a spec enemy")
		local odd = table.clone(KEEP)
		odd.chest = { rolls = 1, rarity = "Legendary" }
		t.expect(not pcall(Dungeon.chestSpec, Config, odd))
	end)

	t.test("revives, keys and passes from the spec", function()
		Catalogue.new(Config.monetization, {})
		local data = Rules.defaults()
		t.expect(not Dungeon.useRevive(data), "no revive bought")
		t.expect(Dungeon.grantRevive(data) and Dungeon.useRevive(data) and data.revives == 0)
		local none = Dungeon.perks(Config, function()
			return false
		end)
		t.expect(none.xp == 1 and none.capacity == Config.gear.capacity)
		local both = Dungeon.perks(Config, function()
			return true
		end)
		t.expect(both.xp == 2 and both.capacity == 48)
	end)
end
