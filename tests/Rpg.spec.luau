local Config = require("../templates/rpg/src/shared/Config")
local Rules = require("../templates/rpg/src/shared/Rules")

local function hero(class: string)
	local data = Rules.defaults()
	assert(Rules.pickClass(Config, data, class))
	return data
end

return function(t)
	t.test("xp curve grows and level ups grant stat points", function()
		t.expect(Rules.xpToNext(Config, 1) == 50 and Rules.xpToNext(Config, 4) == 400)
		local data = hero("warden")
		t.expect(Rules.addXp(Config, data, 49) == 0 and data.level == 1)
		t.expect(Rules.addXp(Config, data, 1 + 141 + 10) == 2, "one grant can cover two levels")
		t.expect(data.level == 3 and data.xp == 10 and data.points == 6)
		t.expect(not pcall(Rules.addXp, Config, data, -5), "negative xp is rejected")
		Rules.addXp(Config, data, 10 ^ 7)
		t.expect(
			data.level == Config.xp.maxLevel and data.xp > 0,
			"xp past max level is kept for renown"
		)
	end)

	t.test("game feel: a swing at thin air whiffs at most every few seconds", function()
		t.expect(Rules.whiffs(nil, 10) and not Rules.whiffs(10, 12), "not again within 3 s")
		t.expect(Rules.whiffs(10, 10 + Rules.WHIFF_SECONDS), "again after WHIFF_SECONDS")
	end)

	t.test("class is picked once from the spec", function()
		local data = Rules.defaults()
		t.expect(not Rules.pickClass(Config, data, "pirate"), "unknown class")
		t.expect(not Rules.pickClass(Config, data, 5), "non-string id")
		t.expect(Rules.pickClass(Config, data, "mystic") and data.class == "mystic")
		t.expect(not Rules.pickClass(Config, data, "warden"), "no second pick")
	end)

	t.test("stat points only spend what was earned", function()
		local data = hero("ranger")
		Rules.addXp(Config, data, 50)
		t.expect(not Rules.spend(data, "luck", 1), "unknown stat")
		t.expect(not Rules.spend(data, "speed", 4), "more than earned")
		t.expect(not Rules.spend(data, "speed", 0.5) and not Rules.spend(data, "speed", 0))
		t.expect(Rules.spend(data, "speed", 2) and data.points == 1)
		t.expect(Rules.stats(Config, data).speed == 7)
	end)

	t.test("stats scale health, power, armour, speed and mana", function()
		local warden = Rules.derived(Config, hero("warden"))
		t.expect(warden.maxHealth == 132 and math.abs(warden.power - 1.25) < 1e-9)
		t.expect(math.abs(warden.reduction - 4 / 44) < 1e-9 and warden.maxMana == 26)
		local mystic = hero("mystic")
		t.expect(math.abs(Rules.derived(Config, mystic).power - 1.3) < 1e-9, "magic uses mana")
		Rules.addXp(Config, mystic, 10 ^ 7)
		Rules.spend(mystic, "speed", mystic.points)
		local fast = Rules.derived(Config, mystic)
		t.expect(fast.walkSpeed == Config.scaling.walkSpeed.max, "walk speed is capped")
		t.expect(fast.maxHealth == 100 + 290 + 16, "health grows per level")
		t.expect(not pcall(Rules.stats, Config, Rules.defaults()), "stats need a class")
	end)
end
