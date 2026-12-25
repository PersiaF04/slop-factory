local Config = require("../templates/defense/src/shared/Config")
local Trade = require("../templates/defense/src/shared/Trade")

local function saves()
	local a = { units = { pebble_flinger = 3, spark_totem = 2 }, loadout = { "spark_totem" } }
	local b = { units = { pebble_flinger = 1, frost_fern = 4 }, loadout = { "frost_fern" } }
	return a, b
end

return function(t)
	t.test("offers: owned, distinct, at most SIZE, and the giver keeps a unit", function()
		local a = saves()
		t.expect(Trade.valid(a, { "spark_totem" }) and Trade.valid(a, {}))
		t.expect(not Trade.valid(a, { "frost_fern" }), "not owned")
		t.expect(not Trade.valid(a, { "spark_totem", "spark_totem" }), "repeated")
		t.expect(not Trade.valid(a, { "spark_totem", "pebble_flinger" }), "would own nothing")
		t.expect(not Trade.valid(a, { "a", "b", "c" }), "too many")
	end)

	t.test("both confirm: units swap with their levels and leave the giver's loadout", function()
		local a, b = saves()
		local data = { A = a, B = b }
		local trade = Trade.new("A", "B")
		t.expect(Trade.offer(trade, "A", a, { "pebble_flinger" }))
		t.expect(Trade.offer(trade, "B", b, { "frost_fern" }))
		t.expect(Trade.confirm(Config, trade, "A", function(p)
			return data[p]
		end) == "waiting")
		-- An offer change clears both confirmations.
		t.expect(Trade.offer(trade, "B", b, { "frost_fern" }) and next(trade.confirmed) == nil)
		Trade.confirm(Config, trade, "A", function(p)
			return data[p]
		end)
		local result = Trade.confirm(Config, trade, "B", function(p)
			return data[p]
		end)
		t.expect(result == "swapped", result)
		t.expect(a.units.frost_fern == 4 and a.units.pebble_flinger == nil)
		t.expect(b.units.pebble_flinger == 3 and b.units.frost_fern == nil)
		t.expect(b.loadout[1] == "pebble_flinger", "an emptied loadout takes a remaining unit")
	end)

	t.test("no dupes, no gifts, no lopsided or mirrored swaps", function()
		local function run(giveA, giveB, change)
			local a, b = saves()
			local trade = Trade.new("A", "B")
			trade.offers.A, trade.offers.B = giveA, giveB
			if change then
				change(a, b)
			end
			local dataOf = function(p)
				return if p == "A" then a else b
			end
			Trade.confirm(Config, trade, "A", dataOf)
			return Trade.confirm(Config, trade, "B", dataOf), a, b
		end
		t.expect(run({ "spark_totem" }, { "pebble_flinger" }) == "trade too uneven") -- 100 vs 1
		t.expect(run({ "spark_totem" }, {}) == "both sides must offer")
		t.expect(run({ "pebble_flinger" }, { "pebble_flinger" }) == "same unit on both sides")
		local result, a = run({ "pebble_flinger" }, { "frost_fern" }, function(seller)
			seller.units.pebble_flinger = nil -- sold or traded elsewhere before the swap
		end)
		t.expect(result == "units changed" and a.units.frost_fern == nil)
		t.expect(not Trade.offer(Trade.new("A", "B"), "C", {}, {}), "outsiders can't offer")
	end)

	t.test("each side sees its own offer, the other's unit names and both ticks", function()
		local a, b = saves()
		local trade = Trade.new("A", "B")
		Trade.offer(trade, "A", a, { "pebble_flinger" })
		Trade.offer(trade, "B", b, { "frost_fern" })
		trade.confirmed.B = true
		local view = Trade.view(Config, trade, "A", "B")
		t.expect(view.mine[1] == "pebble_flinger" and view.theirs[1] == "Frost Fern")
		t.expect(not view.confirmed[1] and view.confirmed[2])
		local offer = Trade.toggle({ "pebble_flinger" }, "frost_fern")
		t.expect(#offer == 2 and #Trade.toggle(offer, "pebble_flinger") == 1)
	end)
end
