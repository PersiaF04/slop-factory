-- Storm Breaker (#1756 P1): the shared clock, phases, weak spots, strikes and the orb split.
local S = require("../templates/simulator/src/shared/StormBreaker")

return function(t)
	t.test("the clock runs calm, a warn, then the fight, every 5 minutes", function()
		local fightAt = S.EVERY - S.FIGHT
		t.expect(S.state(0) == "calm" and S.state(fightAt - S.WARN - 1) == "calm", "calm")
		t.expect(S.state(fightAt - 1) == "warn", "the rumble")
		local phase, into = S.state(S.EVERY * 3 + fightAt + 5)
		t.expect(phase == "fight" and into == 5, "the fight, 5 s in")
	end)

	t.test("HP scales with players; phases follow HP left", function()
		t.expect(S.hp(1) == S.HP and S.hp(6) == S.HP * 4, "+60% a player")
		t.expect(
			S.phase(400, 400) == 1 and S.phase(200, 400) == 2 and S.phase(100, 400) == 3,
			"thirds"
		)
	end)

	t.test("weak spots hop on their beat, more of them in later phases", function()
		local a, b = S.spots(9, 1, 0.5), S.spots(9, 1, 3.9)
		t.expect(#a == 1 and a[1].yaw == b[1].yaw, "same hop, same spot")
		t.expect(S.spots(9, 1, 4.1)[1].yaw ~= a[1].yaw, "the next hop moves it")
		t.expect(#S.spots(9, 3, 0) == 3, "three in phase 3")
		t.expect(S.damage(true) == S.CRIT and S.damage(false) == 1, "crits")
	end)

	t.test("strikes land in the arena on their beat and catch who stands inside", function()
		for k = 1, 20 do
			local s = S.strike(4, 2, k, 10)
			t.expect(s.x * s.x + s.z * s.z <= S.ARENA * S.ARENA + 1e-6, "inside the arena")
			t.expect(
				s.at == 10 + k * S.PHASES[2].every and s.radius == S.PHASES[2].radius,
				"on the beat"
			)
		end
		local s = S.strike(4, 2, 1, 0)
		t.expect(
			S.caught(s, s.x + s.radius - 1, s.z) and not S.caught(s, s.x + s.radius + 1, s.z),
			"the ring"
		)
	end)

	t.test("everyone who hit gets the floor; the rest follows damage", function()
		local orbs = S.split(3, { a = 300, b = 100, c = 1 })
		t.expect(orbs.c >= S.FLOOR and orbs.a > orbs.b and orbs.b > orbs.c, "floor, then damage")
		t.expect(orbs.a + orbs.b + orbs.c <= S.ORBS * 3, "never more than the burst")
		t.expect(next(S.split(3, {})) == nil, "nobody hit, nobody paid")
	end)
end
