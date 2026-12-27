-- TrainPower (#1204): the Train button's charge ring, power tiers, Breeze burst throttle and
-- auto-train tag, all pure display rules over what the server already decided.
local TrainPower = require("../templates/simulator/src/shared/TrainPower")
local Theme = require("../templates/simulator/src/shared/Theme")
local Rules = require("../templates/simulator/src/shared/Rules")

return function(t)
	t.test("tiers rise with the upgrade level, each a Theme token", function()
		t.expect(TrainPower.tier(nil) == 1 and TrainPower.tier(-3) == 1, "no level is tier 1")
		t.expect(TrainPower.tier(4) == 1 and TrainPower.tier(5) == 2, "the tier 2 step")
		local top, tone = TrainPower.tier(10000)
		t.expect(top == #TrainPower.TIERS and tone == "premium", `top {top} {tone}`)
		local last = -1
		for _, tier in TrainPower.TIERS do
			t.expect(Theme.base[tier.tone] ~= nil, `{tier.tone} is a token`)
			t.expect(tier.at > last, "thresholds ascend")
			last = tier.at
		end
	end)

	t.test("the ring fills with the server's combo and draws clockwise", function()
		local max = Rules.COMBO.max
		t.expect(TrainPower.fill(nil, max) == 0 and TrainPower.fill(1, max) == 0, "empty")
		t.expect(TrainPower.fill(max, max) == 1 and TrainPower.fill(max + 9, max) == 1, "full")
		t.expect(TrainPower.fill(5, 1) == 0, "a one-level combo never divides by zero")
		local r, l = TrainPower.ring(0)
		t.expect(r == 0 and l == 180, `empty {r} {l}`)
		r, l = TrainPower.ring(0.5)
		t.expect(r == 180 and l == 180, `half {r} {l}`)
		r, l = TrainPower.ring(0.75)
		t.expect(r == 180 and l == 270, `three quarters {r} {l}`)
		r, l = TrainPower.ring(2)
		t.expect(r == 180 and l == 360, `clamped {r} {l}`)
	end)

	t.test("Breeze bursts are throttled and capped", function()
		t.expect(TrainPower.burst(5, 0, 10) == 1, "a small gain is one bit")
		t.expect(TrainPower.burst(5000, 0, 10) == 4, "a big gain grows")
		t.expect(TrainPower.burst(1e12, 0, 10) == TrainPower.BURST_MAX, "capped")
		t.expect(TrainPower.burst(5, 9.9, 10) == 0, "inside the gap")
		t.expect(TrainPower.burst(0, 0, 10) == 0, "no gain, no burst")
		t.expect(TrainPower.BURST_MAX <= 8, "inside FxPool.BUDGET.coins")
	end)

	t.test("the auto tag counts only owned, real autoTrain passes", function()
		local passes = {
			{ id = 1, perk = { autoTrain = true } },
			{ id = 2, perk = { autoTrain = 5 } },
			{ id = 3, perk = { luck = 2 } },
			{ id = 0, perk = { autoTrain = true } },
		}
		local function none(_: number)
			return false
		end
		local function all(_: number)
			return true
		end
		t.expect(TrainPower.autoTaps(passes, none) == 0, "none owned")
		t.expect(TrainPower.autoTaps(passes, all) == 6, "owned passes stack; id 0 skipped")
		t.expect(TrainPower.autoText(0) == "", "no tag")
		t.expect(TrainPower.autoText(1) == TrainPower.TEXT.auto, "one tap a second")
		t.expect(TrainPower.autoText(6) == "Auto x6", TrainPower.autoText(6))
	end)
	t.test("the per-tap line reads the server's PerTap, blank until it arrives", function()
		local function abbr(n)
			return if n >= 1000 then `{n // 1000}K` else tostring(n)
		end
		t.expect(TrainPower.rateText(36, "Breeze", abbr) == "+36 Breeze per tap")
		t.expect(TrainPower.rateText(1500.7, "Breeze", abbr) == "+1K Breeze per tap", "floored")
		t.expect(
			TrainPower.rateText(nil, "Breeze", abbr) == ""
				and TrainPower.rateText(0, "Breeze", abbr) == ""
		)
	end)
end
