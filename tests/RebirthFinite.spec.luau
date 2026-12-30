-- #2105 follow-up: a tampered save's rebirths = 1e30 made Rules.rebirthMultiplier overflow
-- to inf, crashing Multipliers.total's bonus assert or riding a grant into a balance (JSON
-- null on the next save write). The multiplier now clamps at the last count whose power
-- still fits a double, and the actions `pay` fallback refuses a non-finite balance the way
-- Economy.applyAll refuses a non-finite amount.
local Config = require("../templates/simulator/src/shared/Config")
local Economy = require("../packages/framework/src/Economy")
local Multipliers = require("../packages/framework/src/Multipliers")
local Rules = require("../templates/simulator/src/shared/Rules")

local function finite(n: number): boolean
	return n == n and math.abs(n) ~= math.huge
end

return function(t)
	t.test("rebirthMultiplier stays finite at and past 1e30 rebirths", function()
		local per = 1 + Config.rebirth.bonusPerRebirth
		t.expect(not finite(per ^ 1e30), "the unclamped power really does overflow")
		local capped = Rules.rebirthMultiplier(Config, 1e30)
		t.expect(finite(capped) and capped > 1, `x{capped}`)
		for _, n in { 1e30, 1e31, 1e100, math.huge } do
			t.expect(Rules.rebirthMultiplier(Config, n) == capped, `stable at {n}`)
		end
	end)

	t.test("every count the power can represent is unchanged", function()
		local per = 1 + Config.rebirth.bonusPerRebirth
		-- 7447 is the last count with a finite x1.1^n; every reachable count sits below it.
		for _, n in { 0, 1, 2, 10, 300, 7446, 7447 } do
			t.expect(Rules.rebirthMultiplier(Config, n) == per ^ n, `{n} unchanged`)
		end
		t.expect(Rules.rebirthMultiplier(Config, -1e30) == 1, "negative counts clamp to x1")
	end)

	t.test("a tampered count grants nothing non-finite", function()
		local data = Rules.defaults(Config)
		data.rebirths = 1e30
		local total = Multipliers.total(Rules.stack(Config, data, {}, 0)) -- must not assert
		local gain = Rules.trainGain(Config, "meadow", total)
		local economy = Economy.new(Config.currencies)
		economy:apply("p", data, { currency = "Breeze", amount = gain, reason = "Gameplay" })
		t.expect(finite(economy:balance(data, "Breeze")), "balance stays finite")
	end)

	t.test("the actions pay fallback refuses a non-finite balance", function()
		local actions = Rules.actions(Config, nil, {
			income = function()
				return math.huge
			end,
		})
		local data = Rules.defaults(Config)
		t.expect(not actions.crate("p", data, { grant = { seconds = 600 } }), "inf crate")
		t.expect(data.currencies.Breeze == 0, "nothing written")
		data.currencies.Breeze = math.huge -- an already-corrupt save's balance
		t.expect(
			not Rules.actions(Config).crate("p", data, { grant = { seconds = 600 } }),
			"finite crate onto an inf balance"
		)
		local fresh = Rules.defaults(Config)
		t.expect(Rules.actions(Config).crate("p", fresh, { grant = { seconds = 600 } }))
		t.expect(fresh.currencies.Breeze == 120, `paid {fresh.currencies.Breeze}`)
	end)
end
