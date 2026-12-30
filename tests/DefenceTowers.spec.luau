-- Critter Defence (#1611): the tower maths — slow/chain/splash strikes, shields and
-- armour, level and rarity scaling, and the run reward curve.
local Defence = require("../templates/simulator/src/shared/Defence")
local L = require("../templates/simulator/src/shared/DefenceLayout")

return function(t)
	t.test("ranges suit the plateau: pads cover seconds of path", function()
		local scout = Defence.ENEMIES.scout.speed
		-- Seconds of a scout's walk inside `range` of a pad, on its nearest straight leg.
		local function covers(p: any, range: number): number
			local g = math.min(L.gap("main", p.x, p.z), L.gap("branch", p.x, p.z))
			return 2 * math.sqrt(math.max(0, range ^ 2 - g ^ 2)) / scout
		end
		for towerId, tower in Defence.TOWERS do
			t.expect(tower.range >= 16 and tower.range <= 30, `{towerId} range {tower.range}`)
			local reach, full = 0, 0
			for _, p in L.PADS do
				local c = covers(p, tower.range)
				reach += if c > 0 then 1 else 0
				full += if c >= 1.5 then 1 else 0
			end
			-- Pad 10 sits 22 studs from any path: only the leaf glider's 28 reaches it, and
			-- pads 9 and 11 (15 off) give the 16-stud puff sprite 1 s.
			t.expect(reach >= #L.PADS - 1, `{towerId} reaches path from {reach} pads`)
			t.expect(full >= #L.PADS - 3, `{towerId} covers 1.5 s from {full} pads`)
		end
		for _, p in L.PADS do
			local c = covers(p, Defence.TOWERS.leaf_glider.range)
			t.expect(c >= 1.5 and c <= 5, `leaf glider on pad {p.id}: {c} s`)
		end
	end)
	-- The drawn board is now the Meadow map the run already walked (#1893's long winding path,
	-- 1220 studs): a scout's crossing is about 106 s there, not the old plateau's 40.
	t.test("a scout walks the main route in about 106 s; paces keep their order", function()
		local secs = L.length("main") / Defence.ENEMIES.scout.speed
		t.expect(secs >= 100 and secs <= 112, "scout crossing " .. secs)
		local e = Defence.ENEMIES
		t.expect(e.runner.speed > e.mite.speed and e.mite.speed > e.scout.speed, "fast three")
		t.expect(e.scout.speed > e.glider.speed and e.glider.speed > e.medic.speed, "mid")
		t.expect(e.medic.speed > e.aegis.speed and e.aegis.speed > e.plated.speed, "slow")
		t.expect(e.plated.speed > e.walker.speed, "the walker is slowest")
	end)
	t.test("tower kinds strike the way their looks say", function()
		local target = { dist = 4, hp = 50 }
		local near = { dist = 3, hp = 50, fromTarget = 1 }
		local far = { dist = 30, hp = 50, fromTarget = 40 }
		local pack = { target, near, far }

		local slow = Defence.hits("gale_moth", target, pack)
		t.expect(#slow == 1 and slow[1].slow ~= nil, "gale moth slows one target")
		t.expect(slow[1].slow[1] == Defence.TOWERS.gale_moth.slow, "slow amount")

		local chain = Defence.hits("thunder_ray", target, pack)
		t.expect(#chain == 2, "ray chains to one more drone")
		t.expect(chain[2].damage < chain[1].damage, "chain falls off")

		local splash = Defence.hits("puff_sprite", target, pack)
		t.expect(#splash == 2, "sprite splashes target + the drone beside it")

		local bolt = Defence.hits("leaf_glider", target, pack)
		t.expect(#bolt == 1 and bolt[1].enemy == target, "glider's long bolt is single")

		local flying = { dist = 5, hp = 50, flying = true }
		t.expect(#Defence.hits("puff_sprite", flying, { flying }) == 0, "ground tower misses air")
		t.expect(#Defence.hits("gale_moth", flying, { flying }) > 0, "air tower hits air")
	end)

	t.test("shields soak first and armour trims every hit", function()
		local plated = { hp = 40, armour = 2 }
		t.expect(Defence.apply(plated, 10) == 8, "armour trims")
		t.expect(plated.hp == 32, "hp drops by the trimmed amount")
		local aegis = { hp = 40, shield = 15 }
		t.expect(Defence.apply(aegis, 10) == 0, "shield soaks the whole hit")
		t.expect(aegis.hp == 40 and aegis.shield == 5, "shield spent, hp whole")
		t.expect(Defence.apply(aegis, 10) == 5, "the rest lands once the shield breaks")
	end)

	t.test("damage scales with level and rarity", function()
		local base = Defence.towerDps("thunder_ray", 1, 0)
		t.expect(base == Defence.TOWERS.thunder_ray.dps, "level 1 raw")
		t.expect(Defence.towerDps("thunder_ray", 5, 0) > base, "level scales")
		t.expect(Defence.towerDps("thunder_ray", 1, 1) == base * 2, "rarity bonus scales")
		t.expect(Defence.towerDps("nope", 1, 0) == 0, "unknown species")
	end)

	t.test("rewards grow by wave and mark the milestones", function()
		t.expect(Defence.reward(7).breeze == 7 * Defence.REWARD_PER_WAVE, "breeze per wave")
		t.expect(Defence.reward(10).ticket and not Defence.reward(9).ticket, "ticket at 10")
		t.expect(Defence.reward(30).title and not Defence.reward(29).title, "title at 30")
		t.expect(Defence.placementCost("nope", 0) == math.huge, "can't place an unknown species")
		t.expect(
			Defence.upgradeCost("gale_moth", 3) > Defence.upgradeCost("gale_moth", 1),
			"upgrades climb"
		)
	end)
end
