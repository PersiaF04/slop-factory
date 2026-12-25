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
end
