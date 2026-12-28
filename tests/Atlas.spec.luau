-- Atlas (#1756 E0): the endless Sky Atlas is deterministic, shaped like a sawtooth, never
-- runs out, and pays first clears and new stars, not farming.
local Atlas = require("../templates/simulator/src/shared/Atlas")
local MinigameList = require("../templates/simulator/src/shared/MinigameList")

return function(t)
	t.test("a level is the same for the same (n, seed) and every field is set", function()
		local a, b = Atlas.level(37, 42), Atlas.level(37, 42)
		t.expect(a.type == b.type and a.seed == b.seed and a.goal.text == b.goal.text, "same")
		t.expect(a.episode == 3 and a.pos == 7 and a.kind == "level", `{a.episode}/{a.pos}`)
		local ids = {}
		for _, row in MinigameList.TEXT.rows do
			ids[row[1]] = true
		end
		for n = 1, 300 do
			local l = Atlas.level(n, 9)
			t.expect(ids[l.type], `level {n}: {l.type} is a minigame`)
			t.expect(#l.goal.text > 0 and l.goal.target > 0, `level {n} has a goal`)
		end
	end)

	t.test(
		"episodes are a sawtooth: storm at 10, breathers, boss at 15, a lower restart",
		function()
			t.expect(
				Atlas.level(10, 1).kind == "storm" and Atlas.level(12, 1).kind == "bonus",
				"kinds"
			)
			t.expect(
				Atlas.level(15, 1).kind == "boss" and Atlas.level(15, 1).type == "defence",
				"boss"
			)
			for e = 0, 5 do
				local first = Atlas.difficulty(e * 15 + 1)
				t.expect(
					Atlas.difficulty(e * 15 + 10) > Atlas.difficulty(e * 15 + 9),
					"the storm spikes"
				)
				t.expect(
					Atlas.difficulty(e * 15 + 11) < Atlas.difficulty(e * 15 + 10),
					"then a breather"
				)
				t.expect(
					Atlas.difficulty(e * 15 + 16) < Atlas.difficulty(e * 15 + 15),
					"next starts lower"
				)
				t.expect(Atlas.difficulty(e * 15 + 16) > first, "but above this episode's start")
			end
			t.expect(Atlas.difficulty(100000) == Atlas.CAP, "endless levels clamp at CAP")
		end
	)

	t.test("the map changes pace: no minigame twice in a row", function()
		for seed = 1, 5 do
			for n = 2, 200 do
				t.expect(Atlas.level(n, seed).type ~= Atlas.level(n - 1, seed).type, `{seed}:{n}`)
			end
		end
		local seen = {}
		for n = 1, 60 do
			seen[Atlas.level(n, 3).type] = true
		end
		for _, id in Atlas.TYPES do
			t.expect(seen[id], `{id} shows up in four episodes`)
		end
	end)

	t.test("stars read the goal's direction; harder levels ask more", function()
		local fast = Atlas.level(1, 1)
		for n = 1, 30 do
			local l = Atlas.level(n, 1)
			if l.goal.better == "low" then
				fast = l
				break
			end
		end
		local g = fast.goal.target
		t.expect(Atlas.stars(fast, g + 1) == 0 and Atlas.stars(fast, g) == 1, "meet the bar")
		t.expect(Atlas.stars(fast, g * 0.85) == 2 and Atlas.stars(fast, g * 0.5) == 3, "beat it")
		local boss = Atlas.level(15, 1)
		t.expect(Atlas.stars(boss, boss.goal.target * 1.5) == 3, "high-is-better caps at 3")
		t.expect(
			Atlas.level(150, 1).goal.target > Atlas.level(15, 1).goal.target,
			"lives bar climbs"
		)
	end)

	t.test("first clears pay most, new stars pay half, replays a quarter, fails nothing", function()
		local l = Atlas.level(5, 1)
		local b = Atlas.base(l)
		t.expect(Atlas.reward(l, 1, 0) == b and Atlas.reward(l, 3, 0) == b * 2, "first clear")
		t.expect(Atlas.reward(l, 3, 1) == math.floor(b * 0.5 * 2), "two new stars")
		t.expect(Atlas.reward(l, 2, 3) == math.floor(b * Atlas.REPLAY), "a replay")
		t.expect(Atlas.reward(l, 0, 0) == 0, "a fail")
		t.expect(
			Atlas.base(Atlas.level(12, 1)) > Atlas.base(Atlas.level(11, 1)),
			"bonus clouds pay double"
		)
		t.expect(
			Atlas.base(Atlas.level(16, 1)) > Atlas.base(Atlas.level(1, 1)),
			"later episodes pay more"
		)
	end)
end
