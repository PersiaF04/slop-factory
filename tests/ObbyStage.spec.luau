-- Patchwork Climb (#1756 O1): seeded stages from one kit, tiers that only add pieces, ordered
-- checkpoints, stars by par and deaths, and the weekly tower.
local ObbyStage = require("../templates/simulator/src/shared/ObbyStage")

return function(t)
	t.test("stages are seeded, tiered and use only the pieces their tier allows", function()
		local a, b = ObbyStage.stage(4, 11), ObbyStage.stage(4, 11)
		t.expect(
			a.par == b.par and a.sections[3].piece == b.sections[3].piece,
			"same seed, same stage"
		)
		for n = 1, 15 do
			local s = ObbyStage.stage(n, 5)
			t.expect(#s.sections == ObbyStage.CHECKPOINTS, "one section a checkpoint")
			t.expect(s.tier == ObbyStage.tier(n) and s.tier <= ObbyStage.TIERS, "tier by stage")
			local newest, has = nil, false
			for _, id in ObbyStage.ORDER do
				if ObbyStage.KIT[id].from <= s.tier then
					newest = id
				end
			end
			for i, sec in s.sections do
				t.expect(
					ObbyStage.KIT[sec.piece].from <= s.tier,
					`{sec.piece} allowed at tier {s.tier}`
				)
				t.expect(i == 1 or sec.piece ~= s.sections[i - 1].piece, "no piece twice running")
				has = has or sec.piece == newest
			end
			t.expect(has, `stage {n} shows its tier's newest piece`)
			t.expect(s.par > 0, "a par")
		end
		t.expect(
			ObbyStage.tier(1) == 1 and ObbyStage.tier(7) == 3 and ObbyStage.tier(99) == 5,
			"tiers climb"
		)
		t.expect(
			ObbyStage.tower(3, 2).par == ObbyStage.tower(3, 2).par,
			"the week's tower is shared"
		)
	end)

	t.test("checkpoints go in order and stars come from par and deaths", function()
		t.expect(ObbyStage.reach(0, 1) and not ObbyStage.reach(0, 2), "no skipping ahead")
		t.expect(not ObbyStage.reach(3, 3) and not ObbyStage.reach(10, 11), "no retakes, no 11th")
		local s = ObbyStage.stage(1, 1)
		t.expect(ObbyStage.stars(s, s.par, 1) == 3, "par, one death: three")
		t.expect(ObbyStage.stars(s, s.par, 2) == 2, "two deaths: two")
		t.expect(ObbyStage.stars(s, s.par * 1.6, 0) == 1, "slow: one")
	end)
end
