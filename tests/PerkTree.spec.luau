-- The perk tree (#1179): the spec block's checks, node states, prices, server-side buys and
-- summed bonuses, the grid layout, the hanging string and the tooltip lines.
local PerkTree = require("../templates/simulator/src/shared/PerkTree")
local Config = require("../games/kite-rush/Config")
local Multipliers = require("../packages/framework/src/Multipliers")
local Rules = require("../templates/simulator/src/shared/Rules")

-- A diamond: a opens b and c, and d needs both.
local function node(id, effect, amount, max, cost, needs, growth)
	return {
		id = id,
		name = id,
		effect = effect,
		amount = amount,
		max = max,
		cost = cost,
		needs = needs,
		growth = growth,
	}
end
local config = {
	perkTree = {
		currency = "Gems",
		nodes = {
			node("a", "train", 0.1, 2, 10, nil, 2),
			node("b", "luck", 0.05, 1, 5, { "a" }),
			node("c", "train", 0.5, 1, 7, { "a" }),
			node("d", "train", 1, 1, 9, { "b", "c" }),
		},
	},
}

-- An economy that pays from data.gems and refuses an overdraft.
local economy = {}
function economy:apply(_owner, data, delta)
	if delta.currency ~= "Gems" or data.gems + delta.amount < 0 then
		return false, "short"
	end
	data.gems += delta.amount
	return true
end

return function(t)
	t.test("the shipped Kite Rush tree validates", function()
		local errors = PerkTree.validate(Config.perkTree, Config.currencies)
		t.expect(#errors == 0, table.concat(errors, "; "))
		t.expect(#PerkTree.nodes(Config) >= 6, "a real tree, not a stub")
	end)

	t.test("validate catches loops, duplicates, bad effects and currencies", function()
		local bad = {
			currency = "Robux",
			nodes = {
				{ id = "x", effect = "train", needs = { "y" } },
				{ id = "y", effect = "fly" },
				{ id = "y", effect = "train" },
			},
		}
		local errors = table.concat(PerkTree.validate(bad, { "Gems" }), "\n")
		t.expect(string.find(errors, "currency: unknown Robux", 1, true), errors)
		t.expect(string.find(errors, "nodes[1].needs: y is not an earlier node", 1, true), errors)
		t.expect(string.find(errors, "nodes[2].effect: unknown fly", 1, true), errors)
		t.expect(string.find(errors, "nodes[3].id: duplicate y", 1, true), errors)
	end)

	t.test("a node is locked until every need has a level, then available, then maxed", function()
		local data = { perkTree = {} }
		local a, b, d =
			PerkTree.nodes(config)[1], PerkTree.nodes(config)[2], PerkTree.nodes(config)[4]
		t.expect(PerkTree.state(config, data, a) == "available", "the root is open")
		t.expect(PerkTree.state(config, data, b) == "locked", "b needs a")
		data.perkTree = { a = 1, b = 1 }
		t.expect(PerkTree.state(config, data, b) == "maxed", "b at its max")
		t.expect(PerkTree.state(config, data, d) == "locked", "d also needs c")
		data.perkTree.c = 1
		t.expect(PerkTree.state(config, data, d) == "available", "both needs met")
		t.expect(PerkTree.level({ perkTree = { a = 99 } }, a) == 2, "a save over max is clamped")
		t.expect(PerkTree.level({ perkTree = { a = "x" } }, a) == 0, "junk reads as 0")
	end)

	t.test("buying charges the growing price and refuses the rest", function()
		local data = { gems = 30, perkTree = {} }
		t.expect(PerkTree.cost(PerkTree.nodes(config)[1], 1) == 20, "the second level doubles")
		t.expect(PerkTree.buy(config, economy, nil, data, "a") == true)
		t.expect(data.gems == 20 and data.perkTree.a == 1, "paid 10, level 1")
		t.expect(PerkTree.buy(config, economy, nil, data, "a") == true)
		t.expect(data.gems == 0 and data.perkTree.a == 2, "paid 20, level 2")
		local ok, why = PerkTree.buy(config, economy, nil, data, "a")
		t.expect(not ok and why == "maxed", "no level past max")
		ok, why = PerkTree.buy(config, economy, nil, data, "b")
		t.expect(not ok and why == "short" and data.perkTree.b == nil, "no Gems, no level")
		ok, why = PerkTree.buy(config, economy, nil, { gems = 99 }, "d")
		t.expect(not ok and why == "locked", "a locked node can't be bought")
		ok, why = PerkTree.buy(config, economy, nil, data, "zzz")
		t.expect(not ok and why == "unknown", "an unknown id is refused")
	end)

	t.test("bonuses sum each effect's levels and ignore ids the spec dropped", function()
		local data = { perkTree = { a = 2, b = 1, c = 1, gone = 5 } }
		t.expect(math.abs(PerkTree.bonus(config, data, "train") - 0.7) < 1e-9, "0.1 * 2 + 0.5")
		t.expect(math.abs(PerkTree.bonus(config, data, "luck") - 0.05) < 1e-9)
		t.expect(PerkTree.bonus(config, {}, "train") == 0, "a fresh save adds nothing")
		t.expect(PerkTree.bonus({}, data, "train") == 0, "no tree in the spec")
	end)

	t.test("training levels multiply the whole training stack", function()
		local data = { rebirths = 0, upgrade = 0, perkTree = { gust = 2 } }
		local stack = Rules.stack(Config, data, {}, 0)
		t.expect(math.abs(stack.tree[1] - 0.1) < 1e-9, "two First Gust levels add 10%")
		local base = Multipliers.total(Rules.stack(Config, { rebirths = 0, upgrade = 0 }, {}, 0))
		t.expect(math.abs(Multipliers.total(stack) - base * 1.1) < 1e-9, "x1.1 on everything")
	end)

	t.test("layout puts each node one column past its deepest need", function()
		local spots, cols, rows = PerkTree.layout(config)
		t.expect(spots.a.col == 1 and spots.b.col == 2 and spots.c.col == 2 and spots.d.col == 3)
		t.expect(spots.b.row == 1 and spots.c.row == 2, "siblings stack")
		t.expect(cols == 3 and rows == 2)
	end)

	t.test("a string hangs from end to end with its sag at the middle", function()
		local points = PerkTree.curve({ x = 0, y = 0 }, { x = 100, y = 20 }, 12, 4)
		t.expect(#points == 5, "n + 1 points")
		t.expect(points[1].x == 0 and points[1].y == 0, "starts at a")
		t.expect(points[5].x == 100 and points[5].y == 20, "ends at b")
		t.expect(points[3].x == 50 and points[3].y == 22, "the middle hangs 12 below the chord")
	end)

	t.test(
		"the tooltip says what a level adds, the running total and what the button does",
		function()
			local nodes = PerkTree.nodes(config)
			local fresh = PerkTree.detail(config, { perkTree = {} }, nodes[1], 15)
			t.expect(fresh.state == "available" and fresh.level == "0/2", fresh.level)
			t.expect(fresh.effect == "+10% training", fresh.effect)
			t.expect(fresh.button == "Upgrade: 10 Gems" and fresh.canBuy, fresh.button)
			local data = { perkTree = { a = 1 } }
			local short = PerkTree.detail(config, data, nodes[1], 5)
			t.expect(short.effect == "+10% training, now +10% training", short.effect)
			t.expect(short.button == "Need 15 more Gems" and not short.canBuy, short.button)
			local locked = PerkTree.detail(config, data, nodes[4], 99)
			t.expect(locked.button == "Needs b, c" and not locked.canBuy, locked.button)
			local maxed = PerkTree.detail(config, { perkTree = { a = 2 } }, nodes[1], 99)
			t.expect(maxed.button == "Maxed" and not maxed.canBuy and maxed.level == "2/2")
			local big = PerkTree.detail(config, {}, nodes[1], 0, function(n)
				return `~{n}`
			end)
			t.expect(big.button == "Need ~10 more Gems", "the caller's number format")
		end
	)
end
