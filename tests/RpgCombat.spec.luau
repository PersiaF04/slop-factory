local Combat = require("../templates/rpg/src/shared/Combat")
local Config = require("../templates/rpg/src/shared/Config")
local Rules = require("../templates/rpg/src/shared/Rules")

local function hero(class: string)
	local data = Rules.defaults()
	assert(Rules.pickClass(Config, data, class))
	return data, Combat.state(Config, data)
end

return function(t)
	t.test("kill combo: quick kills chain to +50% XP, a gap only resets it", function()
		local _, state = hero("warden")
		local chain, boost = Combat.combo(state, 0)
		t.expect(chain == 0 and boost == 1, "the first kill starts the chain")
		for i = 1, 7 do
			chain, boost = Combat.combo(state, i * 5)
		end
		t.expect(chain == Combat.COMBO.max and math.abs(boost - 1.5) < 1e-9, "capped at x5")
		chain, boost = Combat.combo(state, 35 + Combat.COMBO.window + 1)
		t.expect(chain == 0 and boost == 1, "a long gap resets")
	end)

	t.test("abilities wait out their cooldown and cost mana", function()
		local data, state = hero("mystic")
		t.expect(state.mana == 56, "starts with full mana")
		t.expect(Combat.use(Config, data, state, "ember_bolt", 10) ~= nil and state.mana == 48)
		local _, why = Combat.use(Config, data, state, "ember_bolt", 11.9)
		t.expect(why == "cooldown" and state.mana == 48, "a refused use costs nothing")
		t.expect(Combat.use(Config, data, state, "ember_bolt", 12) ~= nil, "ready after 2 s")
		state.mana = 3
		t.expect(select(2, Combat.use(Config, data, state, "ember_bolt", 20)) == "mana")
		t.expect(
			select(2, Combat.use(Config, data, state, "cleave", 20)) == "unknown",
			"class only"
		)
		t.expect(select(2, Combat.use(Config, data, state, {}, 20)) == "unknown")
	end)

	t.test("damage scales with power and armour and kills once", function()
		local cleave = Config.abilities[1]
		t.expect(Combat.damage(cleave, 1.25, 0) == 22 and Combat.damage(cleave, 1.25, 0.5) == 11)
		t.expect(Combat.damage(cleave, 0.01, 0.99) == 1, "every hit does at least 1")
		local boar = Combat.spawn(Config, "cinder_boar")
		t.expect(not Combat.hit(boar, 60) and boar.health == 30)
		t.expect(Combat.hit(boar, 60) and boar.health == 0, "the killing blow")
		t.expect(not Combat.hit(boar, 5), "a dead enemy is not killed twice")
		t.expect(not pcall(Combat.spawn, Config, "dragon"))
	end)

	t.test("zones open by level", function()
		local data = hero("warden")
		local deep = table.clone(Config)
		deep.zones = { { id = "ember_hollow", level = 5, enemies = {} } }
		t.expect(Combat.zoneOpen(Config, data, "cinder_glade"))
		t.expect(
			not Combat.zoneOpen(deep, data, "ember_hollow")
				and not Combat.zoneOpen(Config, data, "x")
		)
		Rules.addXp(Config, data, 50 + 141 + 259 + 400)
		t.expect(data.level == 5 and Combat.zoneOpen(deep, data, "ember_hollow"))
	end)

	t.test("spawns carry what the server needs", function()
		local boar = Combat.spawn(Config, "cinder_boar")
		t.expect(boar.drop == 0.35 and boar.damage == 11 and boar.xp == 30)
		t.expect(Rules.defaults().class == "", "no class until one is picked")
	end)

	t.test("mana comes back over time up to the pool", function()
		local _, state = hero("mystic")
		state.mana = 0
		Combat.regen(Config, state, 56, 2)
		t.expect(state.mana == 6)
		Combat.regen(Config, state, 80, 100)
		t.expect(state.mana == 80, "never above the pool")
		local sources = Rules.rollSources(Config)
		t.expect(#sources == 2 and sources[1].rarities == Config.gear.rarities)
		t.expect(not sources[1].paid, "gear drops are free")
		t.expect(sources[2].paid and #sources[2].rarities == 2, "a key run's chest is paid")
	end)
end
