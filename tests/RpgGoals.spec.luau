-- Rpg HUD goals (#295): a next goal and a longer one at every stage of a character.
local Config = require("../templates/rpg/src/shared/Config")
local Cues = require("../packages/framework/src/Cues")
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

	t.test("quests first: a finished one, the active one, one to take, then the level", function()
		local data = hero()
		data.quests.active.ash_cull = 0
		local quest = Rules.goals(Config, data).next
		t.expect(quest.kind == "quest" and Hud.goal(Config, quest) == "Ash Cull 0/5")
		data.quests.active.ash_cull = 5
		t.expect(Hud.goal(Config, Rules.goals(Config, data).next) == "Turn in: Ash Cull")
		data.quests.active.ash_cull, data.xp = nil, 45
		for _, id in { "ash_cull", "warm_letter" } do
			data.quests.done[id] = true
		end
		t.expect(Hud.goal(Config, Rules.goals(Config, data).next) == "Lv 2: 45/50 XP")
	end)

	t.test("a bounty is taken again after each turn-in, so a short goal never runs out", function()
		local Quests = require("../templates/rpg/src/shared/Quests")
		local data = hero()
		data.level = 12
		for _, quest in Config.quests do
			data.quests.done[quest.id] = not quest.repeatable or nil
		end
		t.expect(Rules.goals(Config, data).next.name == "Boar Bounty")
		for _ = 1, 2 do
			t.expect(Quests.accept(Config, data, "boar_bounty"))
			data.quests.active.boar_bounty = 3
			t.expect(Quests.turnIn(Config, data, "boar_bounty") == 90)
		end
		t.expect(Rules.goals(Config, data).next.kind == "take", "taken again")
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
		t.expect(Hud.goal(Config, goals.next) == "Run Hollow Keep")
		t.expect(
			Hud.goal(Config, goals.long) == "Renown 1: 0/8215 XP",
			Hud.goal(Config, goals.long)
		)
	end)

	t.test("renown ranks past max level raise power and roll the long goal on", function()
		local data = hero()
		data.level = Config.xp.maxLevel
		local before = Rules.derived(Config, data).power
		Rules.addXp(Config, data, 2 * 8215 + 15)
		t.expect(select(1, Rules.renown(Config, data)) == 2, "two ranks")
		t.expect(math.abs(Rules.derived(Config, data).power / before - 1.04) < 1e-9, "+2% a rank")
		local rail = Hud.rail(Config, Rules.goals(Config, data))
		t.expect(rail[#rail].id == "renown:rank 3" and rail[#rail].text == "Renown 3: 15/8215 XP")
	end)

	t.test(
		"cues: points pulse the attack stat, new gear dots the bag, a turn-in dots the rail",
		function()
			local state = Cues.new()
			local view = { class = "mystic", points = 3, newGear = 0, goal = nil }
			local shown = Hud.cues(Config, Cues, state, view)
			t.expect(#shown == 1 and shown[1].on == "mana" and shown[1].kind == "pulse")
			view.points, view.newGear = 0, 2
			view.goal = { kind = "turnIn", name = "Ash Cull" }
			shown = Hud.cues(Config, Cues, state, view)
			t.expect(#shown == 2 and shown[1].on == "bag" and shown[2].on == "goal")
			view.newGear, view.goal = 0, nil
			t.expect(
				#Hud.cues(Config, Cues, state, view) == 0,
				"opening the bag and turning in clear them"
			)
			Cues.step(state, 20, false)
			shown = Hud.cues(Config, Cues, state, view)
			t.expect(#shown == 1 and shown[1].kind == "nudge" and shown[1].on == "goal")
			Cues.step(state, 0.5, true)
			t.expect(#Hud.cues(Config, Cues, state, view) == 0, "XP gained clears the nudge")
		end
	)
end
