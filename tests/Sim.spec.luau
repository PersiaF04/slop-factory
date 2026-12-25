local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Engine = require("../tools/sim/engine")

-- A toy model: income `rate` per second, one goal per price in `prices`, then nothing left. Each
-- buy multiplies income by `growth` (1.01 by default); the `rebirthAt`-th goal halves it.
local function toy(rate: number, prices: { number }, rebirthAt: number?, growth: number?): any
	return {
		start = function()
			return { balance = 0, bought = 0, rate = rate }
		end,
		income = function(state)
			return state.rate
		end,
		goals = function(state)
			local price = prices[state.bought + 1]
			if not price then
				return {}
			end
			local rebirth = state.bought + 1 == rebirthAt
			return {
				{
					name = `goal {state.bought + 1}`,
					cost = price,
					rebirth = rebirth,
					buy = function(s)
						s.bought += 1
						s.rate = if rebirth then s.rate / 2 else s.rate * (growth or 1.01)
					end,
				},
			}
		end,
	}
end

return function(t)
	local rules = serde.decode("json", fs.readFile("tools/sim/rules.json"))

	t.test("a steady curve has no breaks", function()
		local prices = table.create(200, 100)
		local report = Engine.run(toy(1, prices), {}, rules, 1)
		t.expect(
			#Engine.breaks(report, rules) == 0,
			table.concat(Engine.breaks(report, rules), "; ")
		)
	end)

	t.test("a long wait for the next goal is a dead zone", function()
		local wait = rules.deadZoneSeconds + 60
		local breaks = Engine.breaks(Engine.run(toy(1, { 10, wait }), {}, rules, 1), rules)
		t.expect(string.find(breaks[1], "dead zone at 10 s: 35%d s for goal 2"), breaks[1])
		t.expect(
			string.find(breaks[2], "nothing left", 1, true),
			"running out of goals is a dead zone"
		)
	end)

	t.test("a rebirth that never earns back its income fails", function()
		local prices = table.create(400, 10)
		local breaks = Engine.breaks(Engine.run(toy(1, prices, 3, 1), {}, rules, 1), rules)
		t.expect(table.find(breaks, "rebirth 1 does not pay back within one session"), "payback")
	end)

	t.test("income that multiplies past the daily cap is inflation", function()
		local report = {
			deadZones = {},
			paybacks = {},
			dailyIncome = { 10, 10 * rules.maxDailyIncomeGrowth + 1 },
		}
		t.expect(string.find(Engine.breaks(report, rules)[1], "inflation on day 2", 1, true))
	end)
end
