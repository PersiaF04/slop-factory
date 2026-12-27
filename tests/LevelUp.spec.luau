-- LevelUp (#1185): the level-up celebration's pure rules — what a climb shows, the save-load
-- guard, and the beats that keep the moment under 2 s.
local LevelUp = require("../templates/simulator/src/shared/LevelUp")
local FxPool = require("../templates/simulator/src/client/ui/FxPool")

local TIERS = { { at = 0, name = "Paper Diamond" }, { at = 5, name = "Box Kite" } }

local function plan(from: number, to: number, tiers: any?)
	return LevelUp.plan({
		from = from,
		to = to,
		bonus = 0.2,
		every = 5,
		currency = "Breeze",
		tiers = tiers,
	})
end

return function(t)
	t.test("one level: the shown level, its per-tap chip, one spin", function()
		local p = plan(2, 3, TIERS) :: any
		t.expect(p.level == 4 and p.ribbon == "Level 4", "the HUD's Lv is the attribute + 1")
		t.expect(not p.milestone and p.kicker == nil and p.spins == 1)
		t.expect(#p.chips == 1 and p.chips[1] == "+20% Breeze per tap", p.chips[1])
		t.expect(p.confetti == LevelUp.CONFETTI.normal)
	end)

	t.test("a milestone climb crossing a kite tier gets the kicker and the kite chip", function()
		local p = plan(3, 5, TIERS) :: any
		t.expect(p.milestone and p.kicker == LevelUp.TEXT.milestone and p.spins == 2)
		t.expect(p.chips[1] == "+40% Breeze per tap", "two levels gained in one burst")
		t.expect(p.chips[2] == "New kite: Box Kite", p.chips[2])
		t.expect(p.confetti == LevelUp.CONFETTI.milestone)
	end)

	t.test("no tiers, no kite chip; no climb, no plan", function()
		t.expect(#(plan(4, 5) :: any).chips == 1)
		t.expect(plan(5, 5) == nil and plan(6, 0) == nil, "a rebirth resets without a party")
	end)

	t.test("only the player's own recent buy celebrates, never a save load", function()
		t.expect(LevelUp.shouldPlay(0, 1, 10, 11))
		t.expect(not LevelUp.shouldPlay(0, 37, nil, 11), "the save loaded: never asked")
		t.expect(not LevelUp.shouldPlay(0, 1, 10, 10 + LevelUp.ASK_WINDOW + 1), "a stale ask")
		t.expect(not LevelUp.shouldPlay(3, 0, 10, 11), "rebirth")
	end)

	t.test("beats run in order and finish under 2 s; confetti stays in budget", function()
		local b = LevelUp.BEATS
		t.expect(b.badge <= b.ribbon and b.ribbon <= b.confetti and b.confetti <= b.chips)
		t.expect(b.chips + 2 * b.chipStep < b.out and b.out < b.done and b.done < 2)
		t.expect(LevelUp.STILL_HOLD < 2)
		t.expect(LevelUp.CONFETTI.milestone <= FxPool.BUDGET.particles)
	end)
end
