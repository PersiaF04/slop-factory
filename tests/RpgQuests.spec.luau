local Config = require("../templates/rpg/src/shared/Config")
local Quests = require("../templates/rpg/src/shared/Quests")
local Rules = require("../templates/rpg/src/shared/Rules")

return function(t)
	t.test("quests are accepted once and gated by level", function()
		local data = Rules.defaults()
		t.expect(Quests.accept(Config, data, "ash_cull"))
		t.expect(select(2, Quests.accept(Config, data, "ash_cull")) == "taken")
		t.expect(select(2, Quests.accept(Config, data, "ember_shards")) == "level")
		t.expect(select(2, Quests.accept(Config, data, "nope")) == "unknown")
		data.level = 2
		t.expect(Quests.accept(Config, data, "ember_shards"))
	end)

	t.test("kill, collect and deliver quests complete and pay xp once", function()
		local data = Rules.defaults()
		data.level = 2
		for _, id in { "ash_cull", "ember_shards", "warm_letter" } do
			Quests.accept(Config, data, id)
		end
		for _ = 1, 4 do
			Quests.progress(Config, data, "kill", "ash_sprite")
		end
		Quests.progress(Config, data, "kill", "cinder_boar")
		Quests.progress(Config, data, "collect", "ash_sprite")
		t.expect(data.quests.active.ash_cull == 4 and data.quests.active.ember_shards == 0)
		t.expect(Quests.turnIn(Config, data, "ash_cull") == 0, "not finished yet")
		for _ = 1, 3 do
			Quests.progress(Config, data, "kill", "ash_sprite")
		end
		t.expect(data.quests.active.ash_cull == 5, "progress stops at the count")
		t.expect(Quests.turnIn(Config, data, "ash_cull") == 60)
		t.expect(Quests.turnIn(Config, data, "ash_cull") == 0, "paid once")
		t.expect(select(2, Quests.accept(Config, data, "ash_cull")) == "taken", "done stays done")
		for _ = 1, 3 do
			Quests.progress(Config, data, "collect", "ember_shard")
		end
		Quests.progress(Config, data, "deliver", "glade_keeper")
		t.expect(Quests.turnIn(Config, data, "ember_shards") == 80)
		t.expect(
			Quests.turnIn(Config, data, "warm_letter") == 40 and next(data.quests.active) == nil
		)
	end)
end
