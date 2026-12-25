local Config = require("../templates/grow/src/shared/Config")
local Rules = require("../templates/grow/src/shared/Rules")
local Trade = require("../templates/grow/src/shared/Trade")

local function garden(crops)
	local data = Rules.defaults(Config)
	data.crops = crops
	return data
end

return function(t)
	t.test("an offer names crops the player holds, at most SIZE", function()
		local data = garden({ { seed = "glowbean" }, { seed = "glowbean", mutation = "Giant" } })
		t.expect(Trade.valid(data, { "glowbean/Plain", "glowbean/Giant" }))
		t.expect(not Trade.valid(data, { "glowbean/Giant", "glowbean/Giant" }), "only one Giant")
		t.expect(not Trade.valid(data, { "dewmelon/Plain" }), "not held")
		t.expect(not Trade.valid(garden({}), { "x", "y", "z", "w" }), "too many")
		t.expect(Trade.value(Config, { "glowbean/Plain", "glowbean/Giant" }) == 60)
	end)

	t.test("both confirm, the crops swap and fill each index; any change re-asks", function()
		local a = garden({ { seed = "glowbean", mutation = "Giant" } })
		local b = garden({ { seed = "glowbean" }, { seed = "glowbean" }, { seed = "dewmelon" } })
		local datas = { A = a, B = b }
		local trade = Trade.new("A", "B")
		t.expect(Trade.offer(trade, "A", a, { "glowbean/Giant" }))
		t.expect(Trade.offer(trade, "B", b, { "glowbean/Plain", "glowbean/Plain" }))
		t.expect(Trade.confirm(Config, trade, "A", datas) == "waiting")
		Trade.offer(trade, "B", b, { "glowbean/Plain" })
		t.expect(trade.confirmed.A == nil, "a changed offer clears confirmations")
		Trade.confirm(Config, trade, "A", datas)
		t.expect(Trade.confirm(Config, trade, "B", datas) == "swapped")
		t.expect(#a.crops == 1 and a.crops[1].mutation == nil and a.index["glowbean/Plain"])
		t.expect(#b.crops == 3 and b.index["glowbean/Giant"] and b.crops[3].mutation == "Giant")
		t.expect(Trade.confirm(Config, Trade.new("A", "B"), "C", datas) == nil, "outsider")
	end)

	t.test("the swap re-checks ownership and fairness", function()
		local a = garden({ { seed = "glowbean", mutation = "Shimmering" } })
		local b = garden({ { seed = "glowbean" } })
		local datas = { A = a, B = b }
		local trade = Trade.new("A", "B")
		Trade.offer(trade, "A", a, { "glowbean/Shimmering" })
		Trade.offer(trade, "B", b, { "glowbean/Plain" })
		Trade.confirm(Config, trade, "A", datas)
		local ok, reason = Trade.confirm(Config, trade, "B", datas)
		t.expect(ok == nil and reason == "unfair trade" and #a.crops == 1, "150 for 15")
		Trade.offer(trade, "B", b, {})
		Trade.confirm(Config, trade, "A", datas)
		t.expect(select(2, Trade.confirm(Config, trade, "B", datas)) == "unfair trade", "no gifts")
		b.crops = { { seed = "dewmelon" } }
		Trade.offer(trade, "B", b, { "dewmelon/Plain" })
		a.crops = {} -- sold before the swap
		Trade.confirm(Config, trade, "A", datas)
		t.expect(select(2, Trade.confirm(Config, trade, "B", datas)) == "a crop is gone")
		t.expect(#b.crops == 1 and next(b.index) == nil, "nothing moved")
	end)
end
