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
end
