local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/tame/src/shared/Config")
local Rules = require("../templates/tame/src/shared/Rules")
local Trade = require("../templates/tame/src/shared/Trade")
local Trades = require("../packages/framework/src/Trades")

local function save(creatures: { any }): any
	local data = Rules.defaults()
	for i, creature in creatures do
		data.roster[`c{i}`] = creature
		data.nextUid = i
	end
	return data
end

return function(t)
	local saves, extra = {}, {}
	local trades = Trades.new({
		inventory = Trade.inventory(Config, Collectibles.new(Config.collection)),
		getData = function(player)
			return Trade.view(saves[player], extra[player] or 0)
		end,
		maxValueRatio = Trade.MAX_VALUE_RATIO,
	})

	t.test("both confirm, creatures swap at bond 0, and nothing is duplicated", function()
		saves.a = save({ { id = "frost_owl", bond = 300 }, { id = "puddle_newt", bond = 5 } })
		saves.b = save({ { id = "moss_hopper", bond = 40 } })
		local trade = trades.open("a", "b")
		t.expect(trades.offer(trade, "a", { "c1" }) and trades.offer(trade, "b", { "c1" }))
		t.expect(trades.confirm(trade, "a") and saves.a.roster.c1, "one confirm swaps nothing")
		t.expect(trades.confirm(trade, "b"))
		t.expect(saves.a.roster.c1 == nil and saves.a.roster.c3.id == "moss_hopper")
		t.expect(saves.a.roster.c3.bond == 0 and saves.b.roster.c2.id == "frost_owl")
		t.expect(saves.b.roster.c2.bond == 0 and Rules.rosterSize(saves.b) == 1)
		t.expect(not trades.confirm(trade, "a"), "a closed trade can't swap again")
	end)

	t.test("the journal lands in the real save and a crash-cut trade finishes on load", function()
		saves.a = save({ { id = "frost_owl", bond = 9 } })
		saves.a.pendingTrades = {}
		local view = Trade.view(saves.a, 0)
		view.pendingTrades.x = { give = { "c1" }, get = { "moss_hopper" } }
		t.expect(next(saves.a.pendingTrades) == "x", "one table with the save")
		local inventory = Trade.inventory(Config, Collectibles.new(Config.collection))
		t.expect(
			Trades.recover(inventory, Trade.view(saves.a, 0)) == 1 and saves.a.roster.c1 == nil
		)
		t.expect(saves.a.roster.c2.id == "moss_hopper" and next(saves.a.pendingTrades) == nil)
	end)

	t.test("followers can't be offered and lopsided trades are refused", function()
		saves.a = save({
			{ id = "star_stag", bond = 0, following = true },
			{ id = "star_stag", bond = 0 },
		})
		saves.b = save({ { id = "puddle_newt", bond = 0 } })
		local trade = trades.open("a", "b")
		t.expect(not trades.offer(trade, "a", { "c1" }), "a follower is equipped")
		t.expect(trades.offer(trade, "a", { "c2" }) and trades.offer(trade, "b", { "c1" }))
		trades.confirm(trade, "a")
		local ok, reason = trades.confirm(trade, "b")
		t.expect(not ok and reason == "trade too uneven" and saves.a.roster.c2, reason)
	end)

	t.test("roster capacity counts each player's pass slots", function()
		local full = {}
		for i = 1, Config.roster.slots do
			full[i] = { id = "puddle_newt", bond = 0 }
		end
		saves.a, saves.b =
			save(full), save({ { id = "ember_fox", bond = 0 }, { id = "ember_fox", bond = 0 } })
		local trade = trades.open("a", "b")
		trades.offer(trade, "a", { "c1" })
		trades.offer(trade, "b", { "c1", "c2" })
		trades.confirm(trade, "a")
		t.expect(select(2, trades.confirm(trade, "b")) == "inventory full")
		extra.a = 6
		trade = trades.open("a", "b")
		trades.offer(trade, "a", { "c1" })
		trades.offer(trade, "b", { "c1", "c2" })
		trades.confirm(trade, "a")
		t.expect(
			trades.confirm(trade, "b") and Rules.rosterSize(saves.a) == Config.roster.slots + 1
		)
	end)

	t.test("offers are short uid lists and both players must ask", function()
		t.expect(Trade.uidList({ "c1", "c2" }) and not Trade.uidList({ "a", "b", "c", "d" }))
		t.expect(not Trade.uidList({ x = "c1" }) and not Trade.uidList("c1"))
		local asked = {}
		t.expect(not Trade.ask(asked, "a", "a") and not Trade.ask(asked, "a", "b"))
		t.expect(Trade.ask(asked, "b", "a") and next(asked) == nil)
	end)

	t.test("the panel toggles creatures in the offer and labels both sides", function()
		t.expect(table.concat(Trade.toggle({ "c1" }, "c2"), ",") == "c1,c2")
		t.expect(table.concat(Trade.toggle({ "c1", "c2" }, "c1"), ",") == "c2")
		t.expect(#Trade.toggle({ "a", "b", "c" }, "d") == Trade.SIZE, "never past SIZE")
		t.expect(Trade.label("ask", "Sam") == "Trade with Sam")
		t.expect(
			Trade.label("offers", "Sam", 1, "Frost Owl")
				== "Trading with Sam\nYou offer 1 (tap your roster)\nThey offer: Frost Owl"
		)
	end)
end
