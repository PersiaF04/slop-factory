local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/rpg/src/shared/Config")
local Gear = require("../templates/rpg/src/shared/Gear")
local Inventory = require("../packages/framework/src/Inventory")
local Odds = require("../packages/framework/src/Odds")
local Rules = require("../templates/rpg/src/shared/Rules")

local COLLECTION = Collectibles.new(Config.gear)
local INVENTORY = Inventory.new({
	collection = COLLECTION,
	capacity = Config.gear.capacity,
	slots = Gear.slots(Config),
})

return function(t)
	t.test("kills drop gear at the enemy chance and the tier odds", function()
		math.randomseed(5)
		local boar = Config.enemies[2]
		local drops, tiers = 0, {}
		for _ = 1, 20000 do
			local item = Gear.drop(boar, math.random, function()
				return Odds.roll(COLLECTION, 1, math.random)
			end)
			if item then
				drops += 1
				tiers[item.rarity] = (tiers[item.rarity] or 0) + 1
			end
		end
		t.expect(math.abs(drops - 7000) < 250, `drops {drops}`)
		t.expect(
			math.abs(tiers.Common / drops - 0.7) < 0.02
				and math.abs(tiers.Epic / drops - 0.05) < 0.01
		)
		t.expect(Gear.drop({ drop = 0 }, math.random, error) == nil, "no drop, no roll")
	end)

	t.test("dry kills fill the pity meter and the pity-th kill always drops", function()
		local data = Rules.defaults()
		local never = function()
			return 1 -- no luck at all
		end
		local draw = function()
			return Config.gear.collectibles[1]
		end
		for kill = 1, Config.gear.pity - 1 do
			t.expect(Gear.drop(Config.enemies[1], never, draw, data, Config.gear.pity) == nil)
			t.expect(data.pity == kill)
		end
		t.expect(Gear.drop(Config.enemies[1], never, draw, data, Config.gear.pity) ~= nil)
		t.expect(data.pity == 0, "a drop resets the meter")
		local lucky = function()
			return 0
		end
		data.pity = 5
		t.expect(Gear.drop(Config.enemies[1], lucky, draw, data) and data.pity == 0)
	end)

	t.test("one item per slot and equipped gear adds stats", function()
		t.expect(Gear.slots(Config) == 3)
		local data = Rules.defaults()
		Rules.pickClass(Config, data, "warden")
		local blade = INVENTORY:add(data, "ash_blade")
		local mail = INVENTORY:add(data, "bark_mail")
		local plate = INVENTORY:add(data, "sunforged_plate")
		t.expect(Gear.equip(INVENTORY, data, blade) and Gear.equip(INVENTORY, data, mail))
		t.expect(
			Gear.equip(INVENTORY, data, plate) and not data.inventory[mail].equipped,
			"swap armour"
		)
		local bonus = Gear.bonus(INVENTORY, data)
		t.expect(bonus[1] == 3 and bonus[2] == 6 and bonus[3] == 0)
		t.expect(Rules.stats(Config, data, bonus).defence == 10)
		t.expect(Rules.derived(Config, data, bonus).reduction == 10 / 50)
		t.expect(not Gear.equip(INVENTORY, data, "i99") and not Gear.equip(INVENTORY, data, 7))
	end)
end
