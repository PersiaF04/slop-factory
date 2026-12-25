local Collectibles = require("../packages/framework/src/Collectibles")
local Inventory = require("../packages/framework/src/Inventory")
local Trades = require("../packages/framework/src/Trades")

local collection = Collectibles.new({
	rarities = { { name = "Common", weight = 1 } },
	collectibles = {
		{ id = "pebble_pup", name = "Pebble Pup", rarity = "Common", value = 1 },
		{ id = "nova_owl", name = "Nova Owl", rarity = "Common", value = 50 },
		{ id = "sun_moth", name = "Sun Moth", rarity = "Common", value = 5, paid = true },
	},
})

local function setup(ratio, allowed)
	local inventory = Inventory.new({ collection = collection, capacity = 3, slots = 1 })
	local saves = { a = {}, b = {}, c = {} }
	local trades = Trades.new({
		inventory = inventory,
		maxValueRatio = ratio,
		paidTradingAllowed = allowed,
		getData = function(player)
			return saves[player]
		end,
	})
	return trades, inventory, saves
end

local function ids(data)
	local list = {}
	for _, item in data.inventory or {} do
		table.insert(list, item.id)
	end
	return table.concat(list, ",")
end

return function(t)
	t.test("both confirm, items swap, any change clears confirmations", function()
		local trades, inventory, saves = setup()
		local pup, owl = inventory:add(saves.a, "pebble_pup"), inventory:add(saves.b, "nova_owl")
		local trade = trades.open("a", "b")
		t.expect(trades.offer(trade, "a", { pup }) and trades.confirm(trade, "a"))
		t.expect(trades.offer(trade, "b", { owl }), "changing an offer resets confirmations")
		t.expect(trades.confirm(trade, "b") and ids(saves.a) == "pebble_pup", "a must re-confirm")
		t.expect(trades.confirm(trade, "a"))
		t.expect(ids(saves.a) == "nova_owl" and ids(saves.b) == "pebble_pup")
	end)

	t.test("no dupes: one trade per player, bad offers, items changed before commit", function()
		local trades, inventory, saves = setup()
		local owl = inventory:add(saves.a, "nova_owl")
		local trade = trades.open("a", "b")
		t.expect(trades.open("a", "c") == nil and trades.open("c", "c") == nil, "busy or self")
		t.expect(not trades.offer(trade, "a", { owl, owl }), "same uid twice")
		t.expect(not trades.offer(trade, "c", {}), "outsider")
		t.expect(not trades.offer(trade, "b", { owl }), "not b's item")
		t.expect(trades.offer(trade, "a", { owl }) and trades.confirm(trade, "a"))
		inventory:remove(saves.a, owl) -- e.g. sold while the trade was open
		local ok, reason = trades.confirm(trade, "b")
		t.expect(not ok and reason == "items changed" and ids(saves.b) == "", "nothing moved")
		trades.forget("a")
	end)

	t.test("value ratio and capacity are enforced on server values", function()
		local trades, inventory, saves = setup(10)
		local pup, owl = inventory:add(saves.a, "pebble_pup"), inventory:add(saves.b, "nova_owl")
		local trade = trades.open("a", "b")
		trades.offer(trade, "a", { pup })
		trades.offer(trade, "b", { owl })
		trades.confirm(trade, "a")
		t.expect(select(2, trades.confirm(trade, "b")) == "trade too uneven")
		local gifts, inv, data = setup()
		local gift = inv:add(data.b, "nova_owl")
		inv:add(data.c, "pebble_pup")
		inv:add(data.c, "pebble_pup")
		inv:add(data.c, "pebble_pup")
		trade = gifts.open("b", "c")
		gifts.offer(trade, "b", { gift })
		gifts.confirm(trade, "b")
		t.expect(
			select(2, gifts.confirm(trade, "c")) == "inventory full" and ids(data.b) == "nova_owl"
		)
	end)

	t.test("offered items stay in escrow until the trade closes", function()
		local trades, inventory, saves = setup()
		local pup, owl = inventory:add(saves.a, "pebble_pup"), inventory:add(saves.b, "nova_owl")
		local trade = trades.open("a", "b")
		trades.offer(trade, "a", { pup })
		t.expect(trades.escrowed("a", pup) and not trades.escrowed("b", owl), "only offered items")
		trades.offer(trade, "b", { owl })
		trades.confirm(trade, "a")
		trades.confirm(trade, "b")
		t.expect(
			not trades.escrowed("a", pup) and not trades.escrowed("b", owl),
			"released on close"
		)
	end)

	t.test("paid items trade only where both players may trade paid items", function()
		local policy = { a = true, b = false }
		local trades, inventory, saves = setup(nil, function(player)
			return policy[player] == true
		end)
		local moth = inventory:add(saves.a, "sun_moth")
		local trade = trades.open("a", "b")
		local ok, reason = trades.offer(trade, "a", { moth })
		t.expect(not ok and reason == "paid item trading not allowed", "b's policy disallows it")
		t.expect(
			trades.offer(trade, "a", { inventory:add(saves.a, "pebble_pup") }),
			"free items still trade"
		)
		trades.forget("a")
		policy.b = true
		trade = trades.open("a", "b")
		t.expect(
			trades.offer(trade, "a", { moth })
				and trades.confirm(trade, "a")
				and trades.confirm(trade, "b")
		)
		t.expect(saves.b.inventory and ids(saves.b) == "sun_moth", "allowed on both sides: swapped")
		local strict, inv, data = setup()
		local paid = inv:add(data.a, "sun_moth")
		t.expect(
			not strict.offer(strict.open("a", "b"), "a", { paid }),
			"no policy check: never trades"
		)
	end)

	t.test("a trade opens only once both players have asked each other", function()
		local asked = {}
		t.expect(not Trades.ask(asked, "a", "a"), "not with yourself")
		t.expect(not Trades.ask(asked, "a", "b") and asked.a == "b")
		t.expect(not Trades.ask(asked, "a", "b"), "asking twice is not consent")
		t.expect(not Trades.ask(asked, "c", "a") and asked.c == "a")
		t.expect(Trades.ask(asked, "b", "a") and asked.a == nil and asked.b == nil)
	end)
end
