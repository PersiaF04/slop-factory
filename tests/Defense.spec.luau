local Config = require("../templates/defense/src/shared/Config")
local Rules = require("../templates/defense/src/shared/Rules")

return function(t)
	t.test("waves grow in count, health and speed, with a boss every fifth", function()
		local first = Rules.wave(Config, 1, "normal")
		t.expect(#first == 6 and first[1].id == "slug" and first[2].id == "beetle")
		t.expect(first[1].health == 20 and first[1].speed == 4 and first[1].reward == 6)
		t.expect(first[6].at == 5, "spaced one second apart")
		local third = Rules.wave(Config, 3, "normal")
		t.expect(#third == 10 and third[1].health == math.ceil(20 * 1.18 ^ 2))
		t.expect(math.abs(third[1].speed - 4 * 1.03 ^ 2) < 1e-9)
		t.expect(third[#third].id ~= "toad" and #Rules.wave(Config, 4, "normal") == 12)
		local fifth = Rules.wave(Config, 5, "normal")
		t.expect(#fifth == 15 and fifth[15].id == "toad" and fifth[15].at == 14, "boss last")
	end)

	t.test("difficulty scales health, rewards and lives", function()
		local hard, easy = Rules.wave(Config, 1, "hard"), Rules.wave(Config, 1, "easy")
		t.expect(hard[1].health == 30 and hard[1].reward == 9)
		t.expect(easy[1].health == 15 and easy[1].reward == 4)
		t.expect(Rules.lives(Config, "hard") == 10 and Rules.lives(Config, "easy") == 30)
		t.expect(not pcall(Rules.wave, Config, 1, "nightmare"), "unknown difficulty")
	end)

	t.test("enemies follow the path and stop at its end", function()
		local path = Config.map.path
		t.expect(Rules.pathLength(path) == 160)
		local x, z = Rules.pointAt(path, 80)
		t.expect(x == 60 and z == 20, `{x}, {z}`)
		x, z = Rules.pointAt(path, 500)
		t.expect(x == 120 and z == 40)
		x, z = Rules.pointAt(path, -5)
		t.expect(x == 0 and z == 0)
	end)

	t.test("targeting modes pick first, strongest or closest within range", function()
		local enemies = {
			{ uid = "a", x = 10, z = 0, progress = 50, health = 10 },
			{ uid = "b", x = 3, z = 0, progress = 30, health = 90 },
			{ uid = "c", x = 1, z = 0, progress = 10, health = 40 },
			{ uid = "far", x = 40, z = 0, progress = 99, health = 999 },
		}
		local function pick(mode: string)
			local target = Rules.target(enemies, 0, 0, 12, mode)
			return target and target.uid
		end
		t.expect(pick("first") == "a" and pick("strongest") == "b" and pick("closest") == "c")
		t.expect(Rules.target(enemies, 100, 100, 12, "first") == nil, "nothing in range")
		enemies[3].health = 90
		t.expect(pick("strongest") == "b", "a tie goes to the one further along")
	end)

	t.test("placing needs the unit in your loadout, a free spot and the cash", function()
		local match = Rules.newMatch(Config, "normal", { "a", "b" })
		t.expect(match.cash.a == 250 and match.lives == 20)
		local loadout = { "pebble_flinger", "frost_fern" }
		local function place(owner, unit, spot)
			return (Rules.place(Config, match, owner, loadout, unit, spot))
		end
		t.expect(not place("a", "spark_totem", 1), "not in loadout")
		t.expect(not place("a", "pebble_flinger", 99), "no such spot")
		t.expect(place("a", "pebble_flinger", 1) == "t1" and match.cash.a == 150)
		t.expect(not place("b", "pebble_flinger", 1), "spot taken")
		t.expect(not place("a", "frost_fern", 2) and match.cash.a == 150, "can't afford")
		t.expect(place("b", "frost_fern", 2) == "t2" and match.cash.b == 75)
		t.expect(not place("c", "pebble_flinger", 3), "not in this match")
	end)

	t.test("upgrades stack stats, cost cash and belong to the tower's owner", function()
		local match = Rules.newMatch(Config, "normal", { "a", "b" })
		match.cash.a = 1000
		local uid =
			Rules.place(Config, match, "a", { "pebble_flinger" }, "pebble_flinger", 1) :: string
		t.expect(not Rules.upgrade(Config, match, "b", uid), "not b's tower")
		t.expect(Rules.upgrade(Config, match, "a", uid) and Rules.upgrade(Config, match, "a", uid))
		t.expect(not Rules.upgrade(Config, match, "a", uid), "no third upgrade")
		t.expect(match.cash.a == 1000 - 100 - 80 - 160)
		local stats = Rules.stats(Config, match.towers[uid], 0.5)
		t.expect(stats.range == 18 and stats.damage == 27 and stats.fireRate == 1.5)
		t.expect(
			not Rules.setMode(match, "b", uid, "closest")
				and not Rules.setMode(match, "a", uid, "x")
		)
		t.expect(
			Rules.setMode(match, "a", uid, "strongest") and match.towers[uid].mode == "strongest"
		)
	end)

	t.test("remote checks accept only spec ids", function()
		local ids = Rules.ids(Config.difficulties)
		t.expect(#ids == 3 and ids[1] == "easy" and ids[3] == "hard")
		t.expect(table.find(Rules.ids(Config.collection.collectibles), "spark_totem"))
	end)

	t.test("the HUD shows wave, lives and your cash, and what tapping a spot does", function()
		local snapshot = {
			wave = 3,
			lives = 17,
			cash = { ["1"] = 120 },
			towers = {
				t1 = { owner = "1", unit = "pebble_flinger", spot = 1, level = 0 },
				t2 = { owner = "2", unit = "frost_fern", spot = 2, level = 0 },
				t3 = { owner = "1", unit = "frost_fern", spot = 3, level = 1 },
			},
		}
		t.expect(
			Rules.status(snapshot, "1") == "Wave 3  Lives 17  $120"
				and Rules.status(snapshot, "9") == "Wave 3  Lives 17  $0"
		)
		local mine = Rules.spotAction(Config, snapshot, "1", 1, "spark_totem")
		t.expect(
			mine.kind == "upgrade"
				and mine.uid == "t1"
				and mine.label == "Upgrade Pebble Flinger $80"
		)
		t.expect(
			Rules.spotAction(Config, snapshot, "1", 2, "spark_totem").kind == "none",
			"someone else's"
		)
		t.expect(
			Rules.spotAction(Config, snapshot, "1", 3, "spark_totem").label == "Frost Fern L1",
			"maxed"
		)
		t.expect(
			Rules.spotAction(Config, snapshot, "1", 4, "spark_totem").label
				== "Place Spark Totem $400"
		)
		snapshot.result = "won"
		t.expect(Rules.status(snapshot, "1") == "Victory!")
	end)
end
