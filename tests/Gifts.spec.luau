-- Playtime gifts on the server (#888): join starts the clock, a claim pays an open slot once
-- and re-publishes, a failed payout keeps the slot open, and leaving ends the session.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Collectibles = require("../packages/framework/src/Collectibles")
local Economy = require("../packages/framework/src/Economy")
local Gifts = require("../templates/simulator/src/server/Gifts")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/simulator/src/shared/Rules")

local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

return function(t)
	t.test("a claim pays an open slot once, on the server clock", function()
		local now, sent, paid, room = 0, {}, {}, true
		local gifts = Gifts.new(config, Rules, {
			now = function()
				return now
			end,
			publish = function(player, state)
				table.insert(sent, { player = player, claimed = table.clone(state.claimed) })
			end,
			pay = function(_, reward)
				table.insert(paid, reward)
				return room
			end,
		})
		local player = {}
		t.expect(not gifts.claim(player, 1), "no session before join")
		gifts.join(player)
		t.expect(#sent == 1 and next(sent[1].claimed) == nil, "join publishes the clock")
		t.expect(not gifts.claim(player, 1) and #paid == 0, "not open at 0 s")
		now = 120
		t.expect(gifts.claim(player, 1) and paid[1].trains == 100, "open at 2 minutes")
		t.expect(not gifts.claim(player, 1) and #paid == 1, "once")
		t.expect(#sent == 2 and sent[2].claimed[1], "a claim re-publishes")
		now, room = 1800, false
		t.expect(not gifts.claim(player, 12), "a full inventory takes nothing")
		room = true
		t.expect(gifts.claim(player, 12) and paid[3].pet == "giftwrap_gecko", "kept open")
		gifts.leave(player)
		t.expect(not gifts.claim(player, 2), "leaving ends the session")
	end)

	t.test("the view lists claimed slots densely, for remotes and attributes", function()
		local view = Gifts.view({ started = 7, claimed = { [12] = true, [3] = true } })
		t.expect(view.started == 7 and table.concat(view.claimed, ",") == "3,12")
	end)

	t.test("each reward really lands: trains, currency, boosts, spins, pets", function()
		local economy = Economy.new(config.currencies)
		local inventory = Inventory.new({
			collection = Collectibles.new(config.collection),
			capacity = 1,
			slots = 1,
		})
		local spins, earned, synced = 0, 0, 0
		local deps = {
			economy = economy,
			inventory = inventory,
			currency = "Breeze",
			now = function()
				return 1000
			end,
			gain = function()
				return 3
			end,
			progress = function(_, _, kind, n)
				earned += if kind == "earn" then n else 0
			end,
			spin = function()
				spins += 1
			end,
			synced = function()
				synced += 1
			end,
		}
		local data = Rules.defaults(config)
		t.expect(Gifts.pay(deps, nil, data, { trains = 100 }) and data.currencies.Breeze == 300)
		t.expect(earned == 300, "counts toward earn quests")
		t.expect(
			Gifts.pay(deps, nil, data, { currency = "Gems", amount = 5 })
				and data.currencies.Gems == 5
		)
		data.questBoosts = { breeze = 1000 + 600 } -- ten minutes left of a quest boost
		Gifts.pay(deps, nil, data, { boost = "breeze", minutes = 5 })
		t.expect(data.questBoosts.breeze == 1000 + 900, "adds on top, never cuts it short")
		Gifts.pay(deps, nil, data, { boost = "luck", minutes = 5 })
		t.expect(data.questBoosts.luck == 1000 + 300, "a fresh boost starts now")
		t.expect(Gifts.pay(deps, nil, data, { spin = 2 }) and spins == 2, "two spins")
		t.expect(
			Gifts.pay(deps, nil, data, { pet = "giftwrap_gecko" }) and synced == 1,
			"the critter"
		)
		t.expect(not Gifts.pay(deps, nil, data, { pet = "giftwrap_gecko" }), "a full inventory")
	end)
end
