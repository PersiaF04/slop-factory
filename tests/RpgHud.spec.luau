local Config = require("../templates/rpg/src/shared/Config")
local Hud = require("../templates/rpg/src/shared/Hud")

return function(t)
	t.test("hud readouts", function()
		t.expect(Hud.status(3, 10, 259, 41.7) == "Lv 3  XP 10/259  Mana 41")
		t.expect(Hud.stat("strength", 7, 2) == "+ Strength (7)")
		t.expect(Hud.stat("mana", 6, 0) == "Mana 6", "no plus without points")
		t.expect(Hud.points(3) == "Stat points: 3")
	end)

	t.test("each class has its ability button", function()
		for _, class in Config.classes do
			t.expect(Hud.ability(Config, class.id), `{class.id} has no ability`)
		end
		t.expect(Hud.ability(Config, "") == nil, "no button before a class is picked")
	end)

	t.test("quest board lines follow the quest state", function()
		local cull = Config.quests[1]
		local quests = { active = {}, done = {} }
		t.expect(select(2, Hud.quest(cull, quests, 1)) == "Take")
		t.expect(select(2, Hud.quest(Config.quests[2], quests, 1)) == nil, "level too low")
		quests.active.ash_cull = 2
		t.expect(
			Hud.quest(cull, quests, 1) == "Ash Cull: 2/5"
				and select(2, Hud.quest(cull, quests, 1)) == nil
		)
		quests.active.ash_cull = 5
		t.expect(select(2, Hud.quest(cull, quests, 1)) == "Turn in")
		quests.active.ash_cull, quests.done.ash_cull = nil, true
		t.expect(Hud.quest(cull, quests, 1) == "Ash Cull: done")
		t.expect(Hud.gear(Config.gear.collectibles[1], true) == "* Ash Blade (Common, weapon)")
	end)

	t.test("game feel: XP gains across level-ups and drops by rarity", function()
		t.expect(Hud.xpGain(Config, 1, 10, 1, 22) == 12)
		t.expect(Hud.xpGain(Config, 1, 40, 2, 5) == 15, "10 to finish level 1, then 5")
		t.expect(Hud.xpGain(Config, 2, 5, 2, 5) == 0)
		local bag = { i1 = { id = "ash_blade" } }
		t.expect(Hud.drop(Config, bag, bag) == nil, "no new item")
		local gear, kind = Hud.drop(Config, bag, { i1 = bag.i1, i2 = { id = "bark_mail" } })
		t.expect(gear.id == "bark_mail" and kind == "reward")
		t.expect(select(2, Hud.drop(Config, {}, { i3 = { id = "sunforged_plate" } })) == "wow")
	end)

	t.test("reward layer: Rare and Epic drops reveal slower and toast the server", function()
		local RewardFx = require("../packages/framework/src/RewardFx")
		local rarities, sent = Config.gear.rarities, {}
		local remote = {
			FireAllClients = function(_, pull)
				table.insert(sent, pull)
			end,
		}
		t.expect(
			RewardFx.revealSeconds(rarities, "Epic") > RewardFx.revealSeconds(rarities, "Common")
		)
		t.expect(
			not RewardFx.toast(
				remote,
				rarities,
				{ player = "A", item = "Ash Blade", rarity = "Common" }
			)
		)
		t.expect(
			RewardFx.toast(remote, rarities, { player = "A", item = "Wind Charm", rarity = "Rare" })
		)
		t.expect(
			#sent == 1
				and string.format(Hud.TEXT.reveal, "Epic", "Sunforged Plate")
					== "Epic Sunforged Plate!"
		)
		local server = require("@lune/fs").readFile("templates/rpg/src/server/init.server.luau")
		t.expect(
			select(2, string.gsub(server, "loot%(", "")) == 3,
			"every drop and chest item goes through loot"
		)
	end)

	t.test("gear index: a set per slot, silhouettes for gear not in the bag", function()
		local StatusScreens = require("../packages/framework/src/StatusScreens")
		local sets = Hud.indexSets(Config)
		t.expect(#sets == 3 and sets[1].name == "Weapon" and #sets[1].items == 2)
		local rows = StatusScreens.index(sets, Hud.owned({ i1 = { id = "ash_blade" } }))
		t.expect(rows[1].count == "1/2" and rows[1].percent == 50)
		t.expect(rows[1].entries[1].text == "Ash Blade" and rows[1].entries[2].text == "???")
		t.expect(string.format(Hud.TEXT.indexItem, "???", "Rare") == "??? (Rare)")
	end)
end
