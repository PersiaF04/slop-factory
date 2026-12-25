-- Rpg HUD goals (#295): a next goal and a longer one at every stage of a character.
local Config = require("../templates/rpg/src/shared/Config")
local Hud = require("../templates/rpg/src/shared/Hud")
local Rules = require("../templates/rpg/src/shared/Rules")

local function hero(): any
	local data = Rules.defaults()
	data.class = "warden"
	return data
end

return function(t)
	t.test("no goals before a class, then take a quest and reach the dungeon", function()
		t.expect(Rules.goals(Config, Rules.defaults()).next == nil)
		local goals = Rules.goals(Config, hero())
		t.expect(goals.next.kind == "take" and goals.next.name == "Ash Cull")
		t.expect(goals.long.kind == "dungeon" and goals.long.need == 3)
		local rail = Hud.rail(Config, goals)
		t.expect(#rail == 3 and rail[1].text == "Take Ash Cull at the Quest Board")
		t.expect(rail[2].text == "Hollow Keep opens at Lv 3 (Lv 1)" and rail[3].id == "maxLevel:30")
		t.expect(rail[2].progress == 1 / 3 and #Hud.rail(Config, {}) == 0)
	end)

	t.test("the active quest or level-up nearest done, and a finished quest first", function()
		local data = hero()
		data.quests.active.ash_cull = 0
		t.expect(Rules.goals(Config, data).next.kind == "level", "an active quest hides the board")
		data.quests.active.ash_cull = 4
		local quest = Rules.goals(Config, data).next
		t.expect(quest.kind == "quest" and Hud.goal(Config, quest) == "Ash Cull 4/5")
		data.xp = 45
		t.expect(Hud.goal(Config, Rules.goals(Config, data).next) == "Lv 2: 45/50 XP")
		data.quests.active.ash_cull = 5
		t.expect(Hud.goal(Config, Rules.goals(Config, data).next) == "Turn in: Ash Cull")
	end)

	t.test("past the dungeon the long goal is max level, and runs fill the endgame", function()
		local data = hero()
		data.level = 3
		t.expect(Hud.goal(Config, Rules.goals(Config, data).long) == "Max Lv 30 (Lv 3)")
		data.level = Config.xp.maxLevel
		for _, quest in Config.quests do
			data.quests.done[quest.id] = true
		end
		local goals = Rules.goals(Config, data)
		t.expect(goals.long == nil and Hud.goal(Config, goals.next) == "Run Hollow Keep")
	end)
end
