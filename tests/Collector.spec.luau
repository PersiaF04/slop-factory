local Catalogue = require("../packages/framework/src/Catalogue")
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/collector/src/shared/Config")
local DailyStreak = require("../packages/framework/src/DailyStreak")
local Economy = require("../packages/framework/src/Economy")
local LiveEvents = require("../packages/framework/src/LiveEvents")
local Inventory = require("../packages/framework/src/Inventory")
local Rebirth = require("../packages/framework/src/Rebirth")
local RewardFx = require("../packages/framework/src/RewardFx")
local Rules = require("../templates/collector/src/shared/Rules")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local View = require("../templates/collector/src/shared/View")

local collection = Collectibles.new(Config.collection)
local function owns(ids: { number })
	return function(passId: number)
		return table.find(ids, passId) ~= nil
	end
end

return function(t)
	t.test("collector sample config passes the framework validators", function()
		Catalogue.new(Config.monetization, Config.currencies)
		local fresh = SaveSchema.new({
			version = Config.saveVersion,
			defaults = Rules.defaults(Config),
			migrations = Rules.migrations,
		}):fresh()
		t.expect(fresh.currencies.Cash == 0 and next(fresh.inventory) == nil)
		t.expect(table.find(Config.currencies, Config.cash), "cash is a currency")
	end)

	t.test("base slots grow with the Extra Slots pass", function()
		t.expect(Rules.slots(Config, owns({})) == 4)
		t.expect(Rules.slots(Config, owns({ 2 })) == 8)
		t.expect(Rules.slots(Config, owns({ 3 })) == 4, "Double Cash adds no slots")
		t.expect(Rules.passBonus(Config, owns({ 2 })) == 0)
		t.expect(Rules.passBonus(Config, owns({ 2, 3 })) == 1)
	end)

	t.test("only placed characters earn, and carried ones stop earning", function()
		local inventory = Inventory.new({ collection = collection, capacity = 20, slots = 2 })
		local data = Rules.defaults(Config)
		local a = inventory:add(data, "pickle_pharaoh") :: string
		local b = inventory:add(data, "wobblesock") :: string
		local c = inventory:add(data, "moon_muffin") :: string
		t.expect(Rules.income(collection, data, {}, 0) == 0, "nothing placed")
		t.expect(inventory:setEquipped(data, a, true) and inventory:setEquipped(data, b, true))
		t.expect(not inventory:setEquipped(data, c, true), "base slots are full")
		t.expect(Rules.income(collection, data, {}, 0) == 11)
		t.expect(Rules.income(collection, data, { [a] = true }, 0) == 2, "a is being stolen")
		t.expect(Rules.income(collection, data, {}, 1) == 22, "Double Cash")
		t.expect(Rules.income(collection, data, {}, 0.5) == 16, "income floors")
	end)
	t.test("the belt keeps at most `size` live offers and drops expired ones", function()
		local belt = { offers = {}, next = 0 }
		for _ = 1, 7 do
			Rules.addOffer(Config, belt, "bagelphant", 0)
		end
		t.expect(belt.offers.o5 and not belt.offers.o6, "full at 5")
		Rules.addOffer(Config, belt, "toastronaut", 20)
		t.expect(belt.offers.o6 and not belt.offers.o1, "old offers expired at their lifetime")
		t.expect(belt.offers.o6.id == "toastronaut" and belt.offers.o6.expires == 40)
	end)

	t.test("a belt offer is sold exactly once, to a buyer who can pay and has room", function()
		local economy = Economy.new(Config.currencies)
		local inventory = Inventory.new({ collection = collection, capacity = 1, slots = 1 })
		local belt = { offers = {}, next = 0 }
		Rules.addOffer(Config, belt, "pickle_pharaoh", 0)
		Rules.addOffer(Config, belt, "wobblesock", 0)
		local rich, poor = Rules.defaults(Config), Rules.defaults(Config)
		rich.currencies.Cash, poor.currencies.Cash = 1000, 10
		local function buy(data, uid, now)
			return Rules.buy(Config, economy, inventory, "p", data, belt, uid, now)
		end
		t.expect(buy(poor, "o1", 1) == nil and belt.offers.o1, "can't afford: offer stays")
		t.expect(buy(rich, "o1", 20) == nil and rich.currencies.Cash == 1000, "expired")
		t.expect(buy(rich, "o1", 1) == "i1" and rich.currencies.Cash == 600)
		t.expect(rich.inventory.i1.id == "pickle_pharaoh" and belt.offers.o1 == nil)
		t.expect(buy(poor, "o1", 1) == nil, "already sold")
		local _, reason = buy(rich, "o2", 1)
		t.expect(reason == "storage full" and rich.currencies.Cash == 600 and belt.offers.o2)
		t.expect(buy(rich, "o9", 1) == nil, "unknown offer")
	end)

	t.test("tapping a goofball you can't afford blows a raspberry, at most every 3 s", function()
		local economy = Economy.new(Config.currencies)
		local inventory = Inventory.new({ collection = collection, capacity = 5, slots = 1 })
		local belt = { offers = {}, next = 0 }
		Rules.addOffer(Config, belt, "moon_muffin", 0)
		local data = Rules.defaults(Config)
		local _, why = Rules.buy(Config, economy, inventory, "p", data, belt, "o1", 1)
		t.expect(Rules.fumbles(why, nil, 1) and belt.offers.o1, `{why}: funny, offer stays`)
		t.expect(not Rules.fumbles(why, 1, 2) and Rules.fumbles(why, 1, 4), "3 s apart")
		t.expect(not Rules.fumbles("storage full", nil, 1) and not Rules.fumbles(nil, nil, 1))
		t.expect(View.fx(collection, "Raspberry", "moon_muffin") == "fail", "plays as a fail")
	end)

	t.test("bases take the lowest free plot", function()
		t.expect(Rules.freePlot({}) == 1 and Rules.freePlot({ a = 1, b = 3 }) == 2)
		t.expect(Rules.freePlot({ a = 2, b = 1 }) == 3)
	end)

	t.test("a base shows its placed characters, carried uids and lock to everyone", function()
		local data = Rules.defaults(Config)
		data.inventory = {
			i1 = { id = "bagelphant", equipped = true },
			i2 = { id = "toastronaut", equipped = false },
		}
		local view = Rules.baseView(data, 2, { i1 = true }, true)
		t.expect(view.plot == 2 and view.placed.i1 == "bagelphant" and view.placed.i2 == nil)
		t.expect(view.carried.i1 and view.locked)
	end)

	t.test("rebirth pays, gives up every character and adds +50% Cash for good", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.inventory, data.currencies.Cash =
			{ i1 = { id = "bagelphant", equipped = true } }, 30000
		local function perform()
			return (Rebirth.perform(Config.rebirth, economy, "p", data))
		end
		t.expect(not Rules.rebirth(data, true, perform) and data.inventory.i1, "busy: refused")
		t.expect(Rules.rebirth(data, false, perform) and next(data.inventory) == nil)
		t.expect(data.rebirths == 1 and data.currencies.Cash == 0)
		t.expect(Rules.bonus(Config, data, owns({ 3 })) == 1.5, "rebirth adds to Double Cash")
		t.expect(not Rules.rebirth(data, false, perform), "the next one costs 45000")
	end)

	-- A greedy player on a seeded belt buys any offer that beats their weakest placed
	-- character and rebirths once they can. The #295 bar: a Rare inside 3 minutes, never a
	-- wait over 5 minutes for the next buy or rebirth, the first rebirth within a session.
	t.test("greedy play never stalls and rebirths within a session", function()
		for seed = 1, 20 do
			local state = seed * 7919
			local function random(): number
				state = (state * 1103515245 + 12345) % 2147483648
				return state / 2147483648
			end
			local economy, data = Economy.new(Config.currencies), Rules.defaults(Config)
			local placed, second, last, rare, first = {}, 0, 0, math.huge, math.huge
			data.currencies.Cash = 50 -- the onboarding grant
			local function progressed()
				t.expect(second - last <= 300, `seed {seed}: waited {second - last}s at {second}`)
				last = second
			end
			while (data.rebirths or 0) < 3 do
				second += 1
				t.expect(second < 3600, `seed {seed}: stuck`)
				local income = 0
				for _, character in placed do
					income += character.income
				end
				local bonus = Rules.bonus(Config, data, owns({}))
				data.currencies.Cash += math.floor(income * (1 + bonus))
				if
					Rules.rebirth(data, false, function()
						return (Rebirth.perform(Config.rebirth, economy, "p", data))
					end)
				then
					placed, first = {}, math.min(first, second)
					progressed()
				elseif second % Config.belt.every == 0 then
					local offer = Collectibles.roll(collection, random)
					local slot = if #placed < Config.base.slots then #placed + 1 else 1
					for index, character in if placed[slot] then placed else {} do
						slot = if character.income < placed[slot].income then index else slot
					end
					local beats = not placed[slot] or offer.income > placed[slot].income
					if beats and data.currencies.Cash >= offer.value then
						data.currencies.Cash -= offer.value
						placed[slot] = offer
						rare = if offer.rarity == "Common" then rare else math.min(rare, second)
						progressed()
					end
				end
			end
			t.expect(
				rare <= 180 and first <= 15 * 60,
				`seed {seed}: rare {rare}s, rebirth {first}s`
			)
		end
	end)

	t.test("goals: the next buy that beats the weakest slot, the rebirth and the index", function()
		local data = Rules.defaults(Config)
		data.currencies.Cash = 100
		data.inventory = { i1 = { id = "wobblesock", equipped = true } }
		local goals = Rules.goals(Config, collection, data, 2, 1)
		t.expect(goals.next.name == "Pickle Pharaoh" and goals.next.seconds == 150, "base full")
		t.expect(goals.rebirth.cost == 30000 and goals.found == 1 and goals.total == 5)
		goals = Rules.goals(Config, collection, data, 0, 2)
		t.expect(goals.next.name == "Toastronaut" and goals.next.seconds == 0, "a slot is free")
		t.expect(goals.rebirth.seconds == nil, "no income yet")
		data.inventory.i1.id, data.rebirths = "moon_muffin", 1
		goals = Rules.goals(Config, collection, data, 90, 1)
		t.expect(goals.next == nil and goals.rebirth.cost == 45000 and goals.found == 2)
		data.inventory = {}
		t.expect(Rules.discover(data) == 2, "the index outlives what the save holds")
		local old = { currencies = { Cash = 5 }, inventory = { i1 = { id = "bagelphant" } } }
		local migrated = Rules.migrations[1](old)
		t.expect(migrated.found.bagelphant and migrated.rebirths == 0, "v1 saves seed the index")
	end)

	t.test("the player list shows Cash, rebirths and the index size", function()
		local data = Rules.defaults(Config)
		data.currencies.Cash, data.rebirths = 120, 2
		data.found = { toastronaut = true, bagelphant = true }
		local stats = Rules.leaderstats(Config, data)
		t.expect(#stats == 3 and stats[1].name == "Cash" and stats[1].value == 120)
		t.expect(stats[2].name == "Rebirths" and stats[2].value == 2)
		t.expect(stats[3].name == "Index" and stats[3].value == 2)
	end)

	t.test(
		"offline earnings: half pay while away, capped at 2 hours, none on a new save",
		function()
			local data = Rules.defaults(Config)
			data.inventory = { i1 = { id = "bagelphant", equipped = true } }
			t.expect(
				Rules.offline(Config, collection, data, 1000, 0) == 0 and data.lastSeen == 1000
			)
			t.expect(Rules.offline(Config, collection, data, 1100, 0) == 900, "18/s x 100 s x 0.5")
			t.expect(
				Rules.offline(Config, collection, data, 1100 + 86400, 1) == 129600,
				"2 h at x2"
			)
			t.expect(Rules.offline(Config, collection, data, 50, 0) == 0, "clock went back")
			t.expect(Rules.migrations[2]({}).lastSeen == 0, "v2 saves start the clock on join")
		end
	)

	t.test("return hooks: a daily Cash streak and +50% Cash on weekends", function()
		local economy, data = Economy.new(Config.currencies), Rules.defaults(Config)
		local saturday, monday = 1798848000, 1799020800 -- 2027-01-02 and 2027-01-04, 00:00 UTC
		t.expect(Rules.eventBoost(Config, LiveEvents, saturday + 3600) == 0.5)
		t.expect(Rules.eventBoost(Config, LiveEvents, monday + 3600) == 0)
		t.expect(Rules.bonus(Config, data, owns({ 3 }), 0.5) == 1.5, "Double Cash + weekend")
		t.expect(DailyStreak.claim(Rules.daily(Config), economy, "p", data, monday))
		t.expect(data.currencies.Cash == 100 and data.daily.streak == 1)
		local streak, event = Rules.returns(Config, data, 0.5)
		t.expect(streak == "Streak day 1: 250 Cash tomorrow" and event == "Weekend: +50% Cash")
		t.expect(select(2, Rules.returns(Config, data, 0)) == "", "no event on weekdays")
	end)

	t.test("a Rare or rarer catch is toasted to the whole server, a Common is not", function()
		local fired = {}
		local remote = {
			FireAllClients = function(_, event)
				table.insert(fired, event)
			end,
		}
		local rarities = Config.collection.rarities
		local catch = { player = "Ana", item = "Toastronaut", rarity = "Common" }
		t.expect(not RewardFx.toast(remote, rarities, catch) and #fired == 0)
		catch.item, catch.rarity = "Moon Muffin Supreme", "Legendary"
		t.expect(RewardFx.toast(remote, rarities, catch) and fired[1].item == catch.item)
		t.expect(RewardFx.isToastWorthy(rarities, "Rare"), "Rares show off too")
	end)
end
