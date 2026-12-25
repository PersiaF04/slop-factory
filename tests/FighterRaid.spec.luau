local Config = require("../templates/fighter/src/shared/Config")
local Raid = require("../templates/fighter/src/shared/Raid")
Raid.use(require("../packages/framework/src/Transform"))

local function fighter(power: number)
	return { stats = { power = power, speed = 0, spirit = 2000 } }
end

-- The sample with three avatar tiers: by total, by rank C, by clearing the first raid boss.
local function tiered(): any
	local config = table.clone(Config)
	local function tier(id: string, multiplier: number, unlock: any): any
		local palette = { aura = "#ff8c42", hair = "#5c3d2e", eyes = "#ffe066" }
		return {
			id = id,
			name = id,
			multiplier = multiplier,
			seconds = 20,
			cooldown = 60,
			aura = id,
			palette = palette,
			unlock = unlock,
		}
	end
	config.transformation = {
		name = "Power Up",
		charge = 2,
		tiers = {
			tier("ember", 1.5, { total = 100 }),
			tier("storm", 2, { milestone = "C" }),
			tier("ascended", 3, { milestone = Config.raids[1].id }),
		},
	}
	return config
end

return function(t)
	t.test(
		"tiers unlock by total, rank and raid milestones; transform picks the strongest",
		function()
			local config, data = tiered(), fighter(0)
			data.stats.spirit = 50
			local ok, reason = Raid.transform(config, data, 0)
			t.expect(not ok and reason == "not strong enough")
			data.stats.spirit = 100
			t.expect(Raid.transform(config, data, 0) and data.transform.tier == "ember")
			t.expect(Raid.multiplier(config, data, 1) == 1, "charging")
			t.expect(Raid.multiplier(config, data, 2) == 1.5)
			t.expect(Raid.earn(config, data, Config.raids[1].id)[1] == "ascended")
			t.expect(not data.transform.unlocked.storm, "rank C needs a bigger total")
			t.expect(Raid.transform(config, data, 82) and data.transform.tier == "ascended")
			t.expect(Raid.multiplier(config, data, 90) == 3)
		end
	)

	t.test("Instant Transform on tiers starts the strongest unlocked, else the first", function()
		local config, data = tiered(), fighter(0)
		t.expect(Raid.force(config, data, 0) and data.transform.tier == "ember")
		Raid.earn(config, data, Config.raids[1].id)
		t.expect(Raid.force(config, data, 5) and data.transform.tier == "ascended")
		t.expect(Raid.multiplier(config, data, 8) == 3)
	end)

	t.test(
		"the first tier needs the total, charges, doubles for its seconds, cools down",
		function()
			local weak, strong = fighter(0), fighter(500)
			weak.stats.spirit = 10
			t.expect(not Raid.transform(Config, weak, 0))
			t.expect(Raid.transform(Config, strong, 0) and Raid.multiplier(Config, strong, 1) == 1)
			t.expect(
				Raid.multiplier(Config, strong, 31) == 2
					and Raid.multiplier(Config, strong, 32) == 1
			)
			local ok, reason = Raid.transform(Config, strong, 100)
			t.expect(not ok and reason == "cooling down")
			t.expect(Raid.transform(Config, strong, 152))
		end
	)

	t.test("a single-form spec is one tier at its total, with no charge-up", function()
		local config = table.clone(Config)
		config.transformation =
			{ name = "Glow", total = 100, multiplier = 2, seconds = 10, cooldown = 5 }
		local data = fighter(0)
		data.stats.spirit = 100
		t.expect(Raid.transform(config, data, 0) and Raid.multiplier(config, data, 0) == 2)
		t.expect(Raid.multiplier(config, data, 10) == 1 and Raid.transform(config, data, 15))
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
				Raid.hit(Config, state, data, "a", "crash_spoon", 2) == 15 and state.health == 0
			)
			local _, reason = Raid.hit(Config, state, data, "a", "crash_spoon", 3)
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
