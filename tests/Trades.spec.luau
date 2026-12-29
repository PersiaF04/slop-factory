local Collectibles = require("../packages/framework/src/Collectibles")
local FakeProfileStore = require("./FakeProfileStore")
local fs = require("@lune/fs")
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

-- Two profiles on a fake ProfileStore and a trade of a's pup for b's owl that "crashes" at
-- `step`: 0 before the journal is saved, 1 after it, 2 after the swap with only a saved.
-- Returns what a fresh server loads and recovers, and the inventory used.
local function crashAt(step: number)
	local saved, never = {}, function()
		return false
	end
	local store = FakeProfileStore(saved, {}).New("Players", {})
	local inventory = Inventory.new({ collection = collection, capacity = 3, slots = 1 })
	local profiles = {}
	for _, key in { "a", "b" } do
		profiles[key] = store:StartSessionAsync(key, { Cancel = never })
	end
	local pup = inventory:add(profiles.a.Data, "pebble_pup")
	local owl = inventory:add(profiles.b.Data, "nova_owl")
	profiles.a:Save()
	profiles.b:Save()
	local trades = Trades.new({
		inventory = inventory,
		getData = function(player)
			return profiles[player].Data
		end,
		persist = function(a, b)
			assert(step > 0, "crash before the journal is saved")
			profiles[a]:Save()
			profiles[b]:Save()
			assert(step > 1, "crash after the journal is saved")
		end,
	})
	local trade = trades.open("a", "b")
	trades.offer(trade, "a", { pup })
	trades.offer(trade, "b", { owl })
	trades.confirm(trade, "a")
	pcall(trades.confirm, trade, "b")
	if step == 2 then
		profiles.a:Save() -- the server dies before b saves again
	end
	for _, key in { "a", "b" } do
		Trades.recover(inventory, saved[key])
	end
	return saved, inventory
end

return function(t)
	t.test("journal: a crash at any step leaves each item owned exactly once", function()
		local wants = { "pebble_pup|nova_owl", "nova_owl|pebble_pup", "nova_owl|pebble_pup" }
		for index, want in wants do
			local step = index - 1
			local saved = crashAt(step)
			local got = `{ids(saved.a)}|{ids(saved.b)}`
			t.expect(got == want, `crash at step {step}: {got}`)
			t.expect(
				next(saved.a.pendingTrades or {}) == nil
					and next(saved.b.pendingTrades or {}) == nil
			)
		end
	end)

	t.test("journal: while persist yields, the trade is locked and its items escrowed", function()
		local trades, inventory, saves = setup()
		local pup, owl = inventory:add(saves.a, "pebble_pup"), inventory:add(saves.b, "nova_owl")
		local trade, checks
		trades = Trades.new({
			inventory = inventory,
			getData = function(player)
				return saves[player]
			end,
			persist = function()
				checks = `{not trades.confirm(trade, "a")},{not trades.offer(trade, "b", {})}`
					.. `,{trades.open("a", "c") == nil},{trades.escrowed("a", pup)}`
			end,
		})
		trade = trades.open("a", "b")
		trades.offer(trade, "a", { pup })
		trades.offer(trade, "b", { owl })
		trades.confirm(trade, "a")
		t.expect(trades.confirm(trade, "b") and ids(saves.a) == "nova_owl")
		t.expect(checks == "true,true,true,true", checks)
		t.expect(not trades.escrowed("a", pup) and trades.open("a", "b") ~= nil, "closed after")
	end)

	t.test("every template that trades persists the journal and finishes it on load", function()
		for _, template in fs.readDir("templates") do
			local path = `templates/{template}/src/server/init.server.luau`
			local split = `templates/{template}/src/server/TradeServer.luau`
			local server = (if fs.isFile(path) then fs.readFile(path) else "")
				.. (if fs.isFile(split) then fs.readFile(split) else "")
			if string.find(server, "Trades.new(", 1, true) then
				for _, needed in
					{ "persist = function", "Trades.recover(", "defaults.pendingTrades = {}" }
				do
					t.expect(string.find(server, needed, 1, true), `{template} lacks {needed}`)
				end
			end
		end
	end)

	t.test("journal: recovery runs a pending trade once, however often it is called", function()
		local saved, inventory = crashAt(1)
		t.expect(Trades.recover(inventory, saved.b) == 0 and ids(saved.b) == "pebble_pup")
		local data = { pendingTrades = { x = { give = {}, get = { "nova_owl" } } } }
		t.expect(Trades.recover(inventory, data) == 1 and Trades.recover(inventory, data) == 0)
		t.expect(ids(data) == "nova_owl", ids(data))
	end)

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

	t.test("upgrades ride along: a traded critter keeps form, enchant and power", function()
		local trades, inventory, saves = setup()
		local pup, owl = inventory:add(saves.a, "pebble_pup"), inventory:add(saves.b, "nova_owl")
		local good = saves.a.inventory[pup]
		good.form, good.enchant, good.power = "golden", "breeze", 9
		local trade = trades.open("a", "b")
		trades.offer(trade, "a", { pup })
		trades.offer(trade, "b", { owl })
		trades.confirm(trade, "a")
		t.expect(trades.confirm(trade, "b"))
		local got
		for _, item in saves.b.inventory do
			if item.id == "pebble_pup" then
				got = item
			end
		end
		t.expect(
			got and got.form == "golden" and got.enchant == "breeze" and got.power == 9,
			"upgrades erased by the trade"
		)
		local data = {
			pendingTrades = {
				x = { give = {}, get = { "nova_owl" }, extras = { { i = 1, form = "golden" } } },
			},
		}
		t.expect(Trades.recover(inventory, data) == 1)
		local recovered = select(2, next(data.inventory))
		t.expect(recovered.form == "golden", "crash recovery keeps the upgrades")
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
