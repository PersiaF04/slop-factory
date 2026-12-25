-- Rpg rested XP (#295 offline reward): time away banks bonus XP that kills spend.
local Config = require("../templates/rpg/src/shared/Config")
local Hud = require("../templates/rpg/src/shared/Hud")
local Rules = require("../templates/rpg/src/shared/Rules")

local HOUR = 3600

return function(t)
	t.test("time offline banks rested XP up to the cap, once per absence", function()
		local data = Rules.defaults()
		t.expect(Rules.rest(Config, data, 10 * HOUR) == 0, "a first join banks nothing")
		data.lastSeen = HOUR -- level 1: 50 XP to next, so 12 an hour, 75 at most
		t.expect(Rules.rest(Config, data, 3 * HOUR) == 25 and data.lastSeen == 0)
		t.expect(Rules.rest(Config, data, 20 * HOUR) == 0, "only after leaving again")
		data.lastSeen = HOUR
		t.expect(Rules.rest(Config, data, 100 * HOUR) == 50 and data.rested == 75, "capped")
		data.lastSeen, data.level = HOUR, Config.xp.maxLevel
		t.expect(Rules.rest(Config, data, 9 * HOUR) == 0, "no rest at max level")
	end)

	t.test("kills pay double until the pool is spent", function()
		local data = Rules.defaults()
		data.rested = 20
		t.expect(Rules.restedBonus(data, 12) == 12 and data.rested == 8)
		t.expect(Rules.restedBonus(data, 12) == 8 and data.rested == 0)
		t.expect(Rules.restedBonus(data, 12) == 0)
	end)

	t.test("the HUD shows the pool only while there is one", function()
		t.expect(Hud.rested(30) == "Rested: +30 XP (kills pay double)")
		t.expect(Hud.rested(0) == "")
	end)
end
