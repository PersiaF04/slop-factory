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
end
