local Config = require("../templates/fighter/src/shared/Config")
local Raid = require("../templates/fighter/src/shared/Raid")

local function fighter(power: number)
	return { stats = { power = power, speed = 0, spirit = 2000 } }
end

return function(t)
	t.test("transformation needs the total, doubles for its seconds, then cools down", function()
		local weak, strong = fighter(0), fighter(500)
		weak.stats.spirit = 10
		t.expect(not Raid.transform(Config, weak, 0))
		t.expect(Raid.transform(Config, strong, 0) and Raid.multiplier(Config, strong, 29) == 2)
		t.expect(Raid.multiplier(Config, strong, 30) == 1)
		local ok, reason = Raid.transform(Config, strong, 100)
		t.expect(not ok and reason == "cooling down")
		t.expect(Raid.transform(Config, strong, 150))
	end)

	t.test("hits need an unlocked technique and are server-paced", function()
		local state, data = Raid.start(Config.raids[1]), fighter(30)
		t.expect(Raid.hit(Config, state, data, "a", "crash_spoon", 0) == 10)
		local amount, reason = Raid.hit(Config, state, data, "a", "crash_spoon", 0.1)
		t.expect(amount == 0 and reason == "too fast")
		local _, locked = Raid.hit(Config, state, data, "a", "sizzle_comet", 1)
		t.expect(locked == "technique locked" and state.health == 2490)
	end)

	t.test(
		"transformed fighters deal double and the last hit is capped at the health left",
		function()
			local state, data =
				Raid.start({ id = "x", name = "X", health = 15, reward = 5 }), fighter(30)
			Raid.transform(Config, data, 0)
			t.expect(
				Raid.hit(Config, state, data, "a", "crash_spoon", 0) == 15 and state.health == 0
			)
			local _, reason = Raid.hit(Config, state, data, "a", "crash_spoon", 1)
			t.expect(reason == "already defeated")
		end
	)

	t.test("every fighter who dealt damage is paid exactly once when the boss falls", function()
		local state = Raid.start({ id = "x", name = "X", health = 30, reward = 7 })
		local a, b, idle = fighter(30), fighter(30), fighter(30)
		Raid.hit(Config, state, a, "a", "crash_spoon", 0)
		t.expect(#Raid.rewards(state) == 0, "nothing until it falls")
		Raid.hit(Config, state, b, "b", "crash_spoon", 0)
		Raid.hit(Config, state, a, "a", "crash_spoon", 1)
		local owed = Raid.rewards(state)
		t.expect(#owed == 2 and owed[1].amount == 7 and #Raid.rewards(state) == 0)
		t.expect(state.damage.idle == nil and idle.hitAt == nil)
	end)
end
