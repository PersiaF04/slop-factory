local Config = require("../templates/defense/src/shared/Config")
local Sim = require("../templates/defense/src/shared/Sim")

local function noBonus()
	return 0
end

-- Runs until the wave is cleared (every enemy killed or leaked), in `dt`-second steps.
local function clear(match, dt)
	repeat
		Sim.step(Config, match, dt, noBonus)
	until (#match.queue == 0 and next(match.enemies) == nil) or match.result
end

return function(t)
	t.test("unopposed enemies walk the path and cost shared lives", function()
		local match = Sim.new(Config, "normal", { "a", "b" })
		t.expect(Sim.startWave(Config, match) and not Sim.startWave(Config, match), "one at a time")
		Sim.step(Config, match, 2.05, noBonus)
		t.expect(#match.queue == 3, "three spawned in the first two seconds")
		clear(match, 5)
		t.expect(match.lives == 14 and match.wave == 1 and match.result == nil)
		t.expect(Sim.startWave(Config, match) and match.wave == 2)
	end)

	t.test("towers kill on the server and every co-op player earns the bounty", function()
		local match = Sim.new(Config, "normal", { "a", "b" })
		match.towers.t1 = { owner = "a", unit = "spark_totem", spot = 1, level = 0, mode = "first" }
		Sim.startWave(Config, match)
		clear(match, 0.5)
		local leaked = 20 - match.lives
		local earned = match.cash.a - 250
		t.expect(match.cash.a == match.cash.b and earned > 0, `earned {earned}`)
		t.expect(
			earned == (3 - math.min(leaked, 3)) * 6 + (3 - math.max(leaked - 3, 0)) * 10
				or leaked == 0
		)
		t.expect(leaked == 0 and earned == 48, `leaked {leaked}, earned {earned}`)
	end)

	t.test("a leaked boss costs five lives, and losing every life ends the match", function()
		local match = Sim.new(Config, "hard", { "a" })
		match.wave = 4
		Sim.startWave(Config, match)
		clear(match, 5)
		t.expect(match.result == "lost" and match.lives <= 0 and match.wave == 5)
		t.expect(not Sim.startWave(Config, match), "no waves after the end")
		local boss = Sim.new(Config, "easy", { "a" })
		boss.queue = { { id = "toad", health = 1, speed = 100, reward = 0, at = 0 } }
		clear(boss, 1)
		t.expect(boss.lives == 25)
	end)

	t.test("step reports each cleared wave once and each boss killed", function()
		local match = Sim.new(Config, "easy", { "a" })
		match.towers.t1 =
			{ owner = "a", unit = "pebble_flinger", spot = 1, level = 0, mode = "first" }
		Sim.startWave(Config, match)
		match.queue = {
			{ id = "slug", health = 1, speed = 4, reward = 6, at = 0 },
			{ id = "toad", health = 1, speed = 4, reward = 0, at = 0 },
		}
		local seen = {}
		repeat
			for _, event in Sim.step(Config, match, 1, noBonus) do
				table.insert(seen, `{event.kind}:{event.detail}`)
			end
		until #match.queue == 0 and next(match.enemies) == nil
		t.expect(table.concat(seen, ",") == "boss-kill:toad,wave-clear:1", table.concat(seen, ","))
		t.expect(#Sim.step(Config, match, 1, noBonus) == 0, "a cleared wave is reported once")
	end)

	t.test("clearing the last wave wins", function()
		local match = Sim.new(Config, "normal", { "a" })
		match.wave = Config.match.waves - 1
		match.towers.t1 =
			{ owner = "a", unit = "pebble_flinger", spot = 1, level = 0, mode = "first" }
		t.expect(Sim.startWave(Config, match) and match.wave == Config.match.waves)
		match.queue = { { id = "slug", health = 1, speed = 4, reward = 6, at = match.time } }
		clear(match, 1)
		t.expect(match.result == "won" and match.lives == 20 and match.cash.a == 256)
		t.expect(match.bounty == 6, "kills add to the match bounty")
	end)

	t.test("one big step plays out like many small ones", function()
		local matches = {}
		for i = 1, 2 do
			matches[i] = Sim.new(Config, "normal", { "a" })
			matches[i].towers.t1 =
				{ owner = "a", unit = "pebble_flinger", spot = 1, level = 0, mode = "first" }
			Sim.startWave(Config, matches[i])
		end
		for _ = 1, 30 do
			Sim.step(Config, matches[1], 1, noBonus)
			for _ = 1, 10 do
				Sim.step(Config, matches[2], 0.1, noBonus)
			end
		end
		t.expect(matches[1].lives == matches[2].lives and matches[1].cash.a == matches[2].cash.a)
		t.expect(matches[1].cash.a > 250, "the flinger got kills")
	end)

	t.test("clients get a snapshot keyed by player id, never the live match", function()
		local match = Sim.new(Config, "normal", { "a" })
		match.towers.t1 =
			{ owner = "a", unit = "pebble_flinger", spot = 1, level = 1, mode = "first" }
		Sim.startWave(Config, match)
		Sim.step(Config, match, 0.5, noBonus)
		local view = Sim.snapshot(match, function(player)
			return `id-{player}`
		end)
		t.expect(view.cash["id-a"] == 250 and view.towers.t1.owner == "id-a" and view.lives == 20)
		t.expect(
			view.enemies.e1.id == "slug" and view.enemies.e1.maxHealth == 20 and view.wave == 1
		)
		view.enemies.e1.health = 0
		t.expect(match.enemies.e1.health > 0, "a copy")
	end)
end
