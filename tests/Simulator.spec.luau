local Catalogue = require("../packages/framework/src/Catalogue")
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/simulator/src/shared/Config")
local DailySpin = require("../packages/framework/src/DailySpin")
local Economy = require("../packages/framework/src/Economy")
local Inventory = require("../packages/framework/src/Inventory")
local Multipliers = require("../packages/framework/src/Multipliers")
local Odds = require("../packages/framework/src/Odds")
local Rules = require("../templates/simulator/src/shared/Rules")
local RewardFx = require("../packages/framework/src/RewardFx")
local roblox = require("@lune/roblox")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local SessionHooks = require("../packages/framework/src/SessionHooks")
local Trades = require("../packages/framework/src/Trades")

return function(t)
	t.test("sample config passes the framework validators", function()
		Collectibles.new(Config.collection)
		Catalogue.new(Config.monetization, Config.currencies)
		local fresh = SaveSchema.new({
			version = Config.saveVersion,
			defaults = Rules.defaults(Config),
			migrations = Rules.migrations,
		}):fresh()
		t.expect(
			fresh.currencies.Breeze == 0 and fresh.currencies.Gems == 0 and fresh.rebirths == 0
		)
		t.expect(Config.zones[1].cost == 0, "first zone is free")
	end)

	t.test("training gain scales with zone and multipliers", function()
		t.expect(Rules.trainGain(Config, "meadow", 1) == 1)
		t.expect(Rules.trainGain(Config, "cliffs", 1) == 2)
		t.expect(Rules.trainGain(Config, "peak", 2.5) == 12)
		t.expect(Rules.trainGain(Config, "nowhere", 1) == 1, "unknown zone gives no bonus")
	end)

	t.test("zones unlock when bought", function()
		local data = Rules.defaults(Config)
		t.expect(
			Rules.isUnlocked(Config, data, "meadow")
				and not Rules.isUnlocked(Config, data, "cliffs")
		)
		data.zones.cliffs = true
		t.expect(
			Rules.isUnlocked(Config, data, "cliffs")
				and not Rules.isUnlocked(Config, data, "nowhere")
		)
	end)

	t.test("multiplier stack combines rebirths, pets and passes", function()
		local data = Rules.defaults(Config)
		t.expect(Multipliers.total(Rules.stack(Config, data, {}, 0)) == 1, "fresh player")
		data.rebirths = 2
		local total = Multipliers.total(Rules.stack(Config, data, { 0.5, 0.5 }, 1))
		local rebirth = (1 + Config.rebirth.bonusPerRebirth) ^ 2
		t.expect(math.abs(total - rebirth * 2 * 2) < 1e-9, `rebirth x{rebirth}, got {total}`)
		t.expect(Rules.trainGain(Config, "cliffs", total) == math.floor(2 * rebirth * 4))
	end)

	-- #975: each rebirth multiplies the last (x1.1 then x1.21 at 0.1), never a flat step.
	t.test("rebirths compound", function()
		local per = 1 + Config.rebirth.bonusPerRebirth
		for _, n in { 0, 1, 2, 10, 300 } do
			local got = Rules.rebirthMultiplier(Config, n)
			t.expect(math.abs(got / per ^ n - 1) < 1e-9, `{n} rebirths: x{got}`)
		end
		local ten = Rules.rebirthMultiplier(Config, 10)
		t.expect(Rules.rebirthMultiplier(Config, 20) / ten > ten * 0.999, "the next 10 double up")
	end)

	t.test("multipliers read short: one decimal, then the abbreviate suffixes", function()
		t.expect(Rules.times(1) == "1" and Rules.times(1.0425) == "1.04")
		t.expect(Rules.times(1.5) == "1.5" and Rules.times(10) == "10" and Rules.times(15) == "15")
		t.expect(Rules.times(999.95) == "999.9")
		t.expect(Rules.times(1250) == "1.2K" and Rules.times(3.46e6) == "3.4M")
		t.expect(Rules.times(1.6e6) == "1.6M" and Rules.times(2e33) == "2.0Dc")
	end)

	t.test("buying a zone spends its cost once", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.currencies.Breeze = 6000
		t.expect(not Rules.unlockZone(Config, economy, "p", data, "peak"), "too expensive")
		t.expect(
			Rules.unlockZone(Config, economy, "p", data, "cliffs")
				and data.currencies.Breeze == 4000
		)
		t.expect(not Rules.unlockZone(Config, economy, "p", data, "cliffs"), "already owned")
		t.expect(not Rules.unlockZone(Config, economy, "p", data, "meadow"), "free zone")
		t.expect(Rules.isUnlocked(Config, data, "cliffs") and data.currencies.Breeze == 4000)
	end)

	t.test("hatching spends once per pet and stops when the inventory is full", function()
		local economy = Economy.new(Config.currencies)
		local inventory = Inventory.new({
			collection = Collectibles.new(Config.collection),
			capacity = 1,
			slots = 1,
		})
		local data = Rules.defaults(Config)
		local roll = function()
			return "gale_moth"
		end
		t.expect(Rules.hatch(Config, economy, inventory, "p", data, roll) == nil, "can't afford")
		data.currencies.Breeze = 1200
		t.expect(
			Rules.hatch(Config, economy, inventory, "p", data, roll) == "i1"
				and data.currencies.Breeze == 700
		)
		t.expect(
			Rules.hatch(Config, economy, inventory, "p", data, roll) == nil
				and data.currencies.Breeze == 700
		)
	end)

	t.test(
		"session summary: this session's gains, then the gap to the next zone or rebirth",
		function()
			local session = Rules.session()
			session.earned, session.hatched = 1200, 3
			local seen = { balance = 1000.4, unlocked = {}, rebirths = 0 }
			local lines = SessionHooks.summary(
				Rules.sessionGains(Config, session),
				Rules.sessionMilestone(Config, seen)
			)
			table.sort(lines)
			t.expect(
				table.concat(lines, "|") == "+1200 Breeze|+3 pets hatched|1000 to Windy Cliffs"
			)
			for _, zone in Config.zones do
				seen.unlocked[zone.id] = true
			end
			local rebirth = Rules.sessionMilestone(Config, seen)
			t.expect(rebirth.name == "Rebirth" and rebirth.needed == Config.rebirth.baseCost)
			seen.rebirths = 2
			t.expect(
				Rules.sessionMilestone(Config, seen).needed > rebirth.needed,
				"rebirths cost more"
			)
		end
	)

	t.test("free daily spin: earned by active play, once a day, odds shown", function()
		t.expect(Rules.spinActive(100, 100 + Rules.SPIN.active), "a recent Train tap is play")
		t.expect(not Rules.spinActive(100, 131) and not Rules.spinActive(nil, 0), "idle isn't")
		local data, day, needs = Rules.defaults(Config), 20000, Rules.SPIN.needs
		for _ = 1, needs[1] do
			DailySpin.play(data, day, 1)
		end
		local prize = DailySpin.spin(data, day, needs, Rules.SPIN.prizes, function()
			return 0.99
		end)
		t.expect(prize and prize.name == "Legendary", "the rarest slice is last")
		t.expect(DailySpin.left(data, day, needs) == needs[2] - needs[1], "the second spin waits")
		DailySpin.play(data, day, needs[2] - needs[1])
		t.expect(DailySpin.spin(data, day, needs, Rules.SPIN.prizes, function()
			return 0
		end) ~= nil, "the second free spin")
		t.expect(DailySpin.left(data, day, needs) == nil, "spent")
		local rows = table.concat(DailySpin.rows(Rules.SPIN.prizes), "|")
		t.expect(
			rows
				== "Nice 30%|Great 20%|Bigger 15%|Huge 12%|Lucky 10%|Jackpot 8%|Mega 4%|Legendary 1%",
			rows
		)
		t.expect(
			string.format(Rules.SPIN_TEXT.won, "Great", "1.2K", "Breeze") == "Great: +1.2K Breeze"
		)
		local card = string.format(Rules.SPIN_TEXT.prize, "1.2K", "Breeze")
		t.expect(card == "+1.2K Breeze" and Rules.SPIN_TEXT.collect ~= "", "the reveal card's text")
	end)

	t.test("momentum: Train taps in a row build a capped combo; a pause drops it", function()
		local level, at = Rules.combo(nil, nil, 0), 0
		t.expect(level == 1 and Rules.comboBonus(level) == 0, "the first tap has no bonus")
		for _ = 1, 30 do
			at += Config.train.cooldown
			level = Rules.combo(level, at - Config.train.cooldown, at)
		end
		t.expect(level == Rules.COMBO.max, "capped")
		t.expect(math.abs(Rules.comboBonus(level) - 0.5) < 1e-9, "+50% at the cap")
		t.expect(Rules.combo(level, at, at + Rules.COMBO.window + 0.01) == 1, "a pause resets it")
		local stack = Rules.stack(Config, Rules.defaults(Config), {}, 0)
		stack.combo = { Rules.comboBonus(level) }
		t.expect(math.abs(Multipliers.total(stack) - 1.5) < 1e-9, "combo is its own source")
		t.expect(string.format(Rules.COMBO_TEXT, 7) == "Combo x7")
		t.expect(Rules.comboBonus(nil) == 0, "Auto Train never builds the combo")
	end)

	t.test("egg pity: a run of commonest hatches ends in a rarer pet for sure", function()
		local data = Rules.defaults(Config)
		t.expect(Rules.pityLeft(data) == Rules.PITY_AFTER, "an old save starts the meter fresh")
		for _ = 1, Rules.PITY_AFTER - 1 do
			Rules.afterRoll(Config, data, "Common")
		end
		t.expect(Rules.pityLeft(data) == 1, "the next egg is the pity roll")
		local pool = Collectibles.new(Rules.pityPool(Config))
		t.expect(pool.byId.puff_sprite == nil and pool.byId.gale_moth ~= nil, "no Common in it")
		for _, r in { 0, 0.5, 0.999 } do
			local pet = Odds.roll(pool, 1, function()
				return r
			end)
			t.expect(pet.rarity ~= "Common", `pity roll {r} gave {pet.id}`)
		end
		Rules.afterRoll(Config, data, "Legendary")
		t.expect(Rules.pityLeft(data) == Rules.PITY_AFTER, "a rarer pet resets the meter")
		t.expect(string.format(Rules.PITY_TEXT, "Rare", 3) == "Rare or rarer for sure in 3")
	end)

	t.test("game feel: an unaffordable egg fumbles at most every few seconds", function()
		local broke = "not enough Breeze"
		t.expect(Rules.fumbles(broke, nil, 10) and not Rules.fumbles(broke, 10, 12))
		t.expect(Rules.fumbles(broke, 10, 13), "again after FUMBLE_SECONDS")
		t.expect(not Rules.fumbles("inventory full", nil, 10), "a full inventory is a goal")
		t.expect(not Rules.fumbles(nil, nil, 10), "a hatch that worked")
	end)

	t.test("pass bonus counts only owned bonus passes", function()
		t.expect(Rules.passBonus(Config, function()
			return false
		end) == 0)
		t.expect(Rules.passBonus(Config, function()
			return true
		end) == 1, "Double Breeze adds +1; Auto Train has no bonus")
	end)

	t.test("numbers abbreviate for small screens", function()
		t.expect(Rules.abbreviate(999) == "999" and Rules.abbreviate(1250) == "1.2K")
		t.expect(Rules.abbreviate(3_460_000) == "3.4M" and Rules.abbreviate(5.6e9) == "5.6B")
		t.expect(Rules.abbreviate(7.8e12) == "7.8T" and Rules.abbreviate(0) == "0")
		t.expect(Rules.abbreviate(4.2e15) == "4.2Qa" and Rules.abbreviate(2.5e21) == "2.5Sx")
		t.expect(Rules.abbreviate(3.3e33) == "3.3Dc" and Rules.abbreviate(9.9e35) == "990.0Dc")
	end)

	t.test("eggs: luck from passes, paid only when Robux buys the currency, direct buys", function()
		t.expect(Rules.luck(Config, function()
			return false
		end) == 1 and Rules.luck(Config, function(id)
			return id == 4
		end) == 2, "Lucky Kite doubles the rarer odds")
		t.expect(not Rules.isPaid(Config, "Breeze") and Rules.isPaid(Config, "Gems"))
		local inventory = Inventory.new({
			collection = Collectibles.new(Config.collection),
			capacity = 5,
			slots = 1,
		})
		local data = Rules.defaults(Config)
		data.currencies.Breeze = 1000
		local function pick()
			return "thunder_ray"
		end
		local economy = Economy.new(Config.currencies)
		t.expect(not Rules.hatch(Config, economy, inventory, "p", data, pick, 1200), "can't afford")
		t.expect(Rules.hatch(Config, economy, inventory, "p", data, pick, 900) == "i1")
		t.expect(data.currencies.Breeze == 100 and data.inventory.i1.id == "thunder_ray")
	end)
	t.test("leaderboard rows show the top and the viewer's gap to the next rank", function()
		local top = {
			{ userId = 1, rank = 1, name = "Ava", score = 1500 },
			{ userId = 2, rank = 2, name = "Bo", score = 7 },
		}
		local rows = Rules.boardRows(top, 3, 4)
		t.expect(rows[1] == "#1 Ava 1.5K" and rows[2] == "#2 Bo 7", rows[1])
		t.expect(rows[3] == "You 4  +4 to #2", rows[3])
		t.expect(Rules.boardRows(top, 3, 9)[3] == "You 9  +1492 to #1", "past #2: aim at #1")
		t.expect(Rules.boardRows(top, 3, 2000)[3] == "You 2.0K  #1", "beats the whole board")
		t.expect(#Rules.boardRows(top, 2, 7) == 2, "a listed player gets no extra row")
		t.expect(Rules.boardRows({}, 3, 0)[1] == "You 0  #1", "empty board")
	end)

	t.test("pet trades swap fair offers once and show each side the other's pets", function()
		local inventory = Inventory.new({
			collection = Collectibles.new(Config.collection),
			capacity = 50,
			slots = 3,
		})
		local saves = { a = Rules.defaults(Config), b = Rules.defaults(Config) }
		local trades = Trades.new({
			inventory = inventory,
			getData = function(p)
				return saves[p]
			end,
			maxValueRatio = Rules.TRADE.maxValueRatio,
		})
		local ray = inventory:add(saves.a, "thunder_ray") :: string
		local moth = inventory:add(saves.b, "gale_moth") :: string
		local trade = trades.open("a", "b")
		t.expect(trades.offer(trade, "a", { ray }) and trades.offer(trade, "b", { moth }))
		local view = Rules.tradeView(Config, trade, "b", "a", saves.a)
		t.expect(view.mine[1] == moth and view.theirs[1] == "Thunder Ray")
		t.expect(
			trades.confirm(trade, "a")
				and Rules.tradeView(Config, trade, "b", "a", saves.a).confirmed[2]
		)
		t.expect(not trades.confirm(trade, "b"), "100 vs 10 is over 4x: refused")
		t.expect(saves.a.inventory[ray] and saves.b.inventory[moth], "nothing moved")
		local glider = inventory:add(saves.b, "leaf_glider") :: string
		local fair = trades.open("a", "b")
		t.expect(trades.offer(fair, "a", { ray }) and trades.offer(fair, "b", { moth, glider }))
		t.expect(trades.confirm(fair, "a") and not trades.confirm(fair, "b"), "100 vs 12: refused")
		fair = trades.open("a", "b")
		local puff = inventory:add(saves.b, "puff_sprite") :: string
		local mothA = inventory:add(saves.a, "gale_moth") :: string
		t.expect(trades.offer(fair, "a", { mothA }) and trades.offer(fair, "b", { glider, puff }))
		t.expect(trades.confirm(fair, "a") and trades.confirm(fair, "b"), "10 vs 3: fair, swapped")
		t.expect(saves.a.inventory[mothA] == nil and inventory:count(saves.a) == 3)
		t.expect(not trades.offer(trades.open("a", "b"), "a", { mothA }), "traded pet is gone")
		t.expect(Rules.petName(Config, "nope") == "nope")
		local allowed = function(p)
			return p == "a"
		end
		t.expect(Rules.canTrade(false, allowed, "a", "b"), "free egg: pets trade freely")
		t.expect(
			not Rules.canTrade(true, allowed, "a", "b") and Rules.canTrade(true, allowed, "a", "a")
		)
	end)

	t.test("trade taps toggle the offer and ask the nearest player in range", function()
		t.expect(table.concat(Rules.toggleOffer({ "i1" }, "i2"), ",") == "i1,i2")
		t.expect(table.concat(Rules.toggleOffer({ "i1", "i2" }, "i1"), ",") == "i2")
		local v = roblox.Vector3.new
		local others = {
			{ player = "far", position = v(40, 0, 0) },
			{ player = "near", position = v(0, 0, 12) },
			{ player = "mid", position = v(20, 0, 0) },
		}
		t.expect(Rules.nearest(v(0, 0, 0), others, 30) == "near")
		t.expect(Rules.nearest(v(0, 0, 0), { others[1] }, 30) == nil, "nobody in range")
	end)

	t.test("goal rail always has a next upgrade, egg, zone and rebirth, then the index", function()
		local seen = { balance = 250, rebirths = 0, unlocked = {}, pets = {}, hatched = 0 }
		local queue = Rules.goals(Config, seen)
		t.expect(queue[1].id == "upgrade:0" and queue[1].progress == 1, "first upgrade affordable")
		t.expect(queue[1].text == "Buy Bigger Kite Lv 1", queue[1].text)
		t.expect(queue[2].id == "egg:0" and queue[2].progress == 0.5, queue[2].id)
		t.expect(queue[3].text == "Unlock Windy Cliffs" and queue[3].progress == 250 / 2000)
		t.expect(queue[4].text == "Rebirth: x1.1 at 100.0K", queue[4].text)
		t.expect(queue[5].text == "Find every pet: 0/4" and #queue == 5)
		seen.eggCost = 25 -- the server's EggCost_ attribute: a first-hatch price reads ready
		t.expect(Rules.goals(Config, seen)[2].progress == 1, "the goal uses the price paid")
		seen.eggCost = nil
		seen.unlocked = { cliffs = true }
		seen.pets, seen.hatched, seen.rebirths, seen.balance = { puff_sprite = true }, 1, 2, 0
		seen.upgrade = 3
		queue = Rules.goals(Config, seen)
		t.expect(queue[1].id == "upgrade:3" and queue[1].text == "Buy Bigger Kite Lv 4")
		t.expect(queue[2].id == "egg:1", "each egg is a fresh goal, so each one celebrates")
		t.expect(queue[3].text == "Unlock Storm Peak" and queue[4].id == "rebirth:2")
		t.expect(string.find(queue[4].text, "x1.33 ", 1, true) and queue[5].progress == 0.25)
		seen.full, seen.unlocked.peak = true, true
		seen.pets = { puff_sprite = true, leaf_glider = true, gale_moth = true, thunder_ray = true }
		queue = Rules.goals(Config, seen)
		t.expect(#queue == 2 and queue[2].id == "rebirth:2", "upgrade and rebirth never run out")
	end)

	t.test("return hooks: egg-sized streak rewards and capped offline earnings", function()
		local daily = Config.liveops.streak -- paid by framework LiveOps (#335)
		t.expect(daily.rewards[1] == Config.egg.cost and daily.rewards[7] == 5 * Config.egg.cost)
		t.expect(daily.currency == Config.egg.currency)
		local golden = require("../games/kite-rush/Config")
		t.expect(golden.liveops.streak.rewards[7] == 5 * golden.egg.cost, "kite-rush: egg-sized")
		local data = Rules.defaults(Config)
		t.expect(Rules.offline(data, 10, 1e9) == 0, "new save: no offline pay")
		data.lastSeen = 1000
		t.expect(Rules.offline(data, 10, 1059) == 0, "under a minute away")
		t.expect(Rules.offline(data, 10, 1000 + 600) == 1200, "10 min at 0.2 trains/s of 10")
		t.expect(Rules.offline(data, 10, 1000 + 86400) == 8 * 3600 * 2, "capped at 8 hours")
		t.expect(Rules.offline(data, 10, 500) == 0, "clock went backwards")
		t.expect(Rules.bestZone(Config, data) == "meadow")
		data.zones = { cliffs = true, peak = true }
		t.expect(Rules.bestZone(Config, data) == "peak")
	end)

	t.test("Gust Hour runs the first 10 minutes of each UTC hour and doubles training", function()
		local hour = 1798200000 - 1798200000 % 3600
		t.expect(Rules.gustBonus(hour) == 1 and Rules.gustBonus(hour + 599) == 1)
		t.expect(Rules.gustBonus(hour + 600) == 0 and Rules.gustBonus(hour + 3599) == 0)
		local on, left = Rules.gust(hour + 90)
		t.expect(on and left == 510)
		t.expect(Rules.gustBanner(Config, hour + 90) == "Gust Hour! x2 Breeze for 8:30")
		t.expect(Rules.gustBanner(Config, hour + 600) == "Next Gust Hour in 50 min")
		local stack = Rules.stack(Config, Rules.defaults(Config), {}, 0)
		stack.event = { Rules.gustBonus(hour) }
		t.expect(Rules.trainGain(Config, "meadow", Multipliers.total(stack)) == 2)
	end)

	t.test("hatch feel: new pets only, and the rarest rarity is a wow", function()
		local before = { i1 = { id = "puff_sprite" } }
		local after = { i1 = { id = "puff_sprite" }, i2 = { id = "thunder_ray" } }
		local feel = Rules.hatchFeel(Config, before, after)
		t.expect(#feel == 1 and feel[1].uid == "i2" and feel[1].kind == "wow")
		after.i3 = { id = "gale_moth" }
		feel = Rules.hatchFeel(Config, { i1 = before.i1, i2 = after.i2 }, after)
		t.expect(#feel == 1 and feel[1].kind == "reward" and feel[1].name == "Gale Moth")
		t.expect(#Rules.hatchFeel(Config, after, after) == 0, "no new pets: no feedback")
	end)

	t.test("training upgrades cost more each level, stack and spend once", function()
		t.expect(Rules.upgradeCost(Config, 0) == 25 and Rules.upgradeCost(Config, 2) == 36)
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.currencies.Breeze = 50
		t.expect(Rules.buyUpgrade(Config, economy, "p", data) and data.upgrade == 1)
		t.expect(data.currencies.Breeze == 25 and not Rules.buyUpgrade(Config, economy, "p", data))
		t.expect(data.upgrade == 1 and data.currencies.Breeze == 25, "can't afford: nothing spent")
		data.upgrade = 5
		local total = Multipliers.total(Rules.stack(Config, data, {}, 0))
		t.expect(math.abs(total - 2) < 1e-9, `5 upgrades at +0.2 = x2, got {total}`)
	end)

	t.test("every fifth upgrade level is a milestone wow", function()
		t.expect(not Rules.isMilestone(0) and not Rules.isMilestone(4))
		t.expect(Rules.isMilestone(5) and Rules.isMilestone(10) and not Rules.isMilestone(11))
	end)

	t.test("rare hatches toast the whole server; common ones stay quiet", function()
		local fired = {}
		local remote = {
			FireAllClients = function(_, event)
				table.insert(fired, event)
			end,
		}
		local rarities = Config.collection.rarities
		t.expect(RewardFx.toast(remote, rarities, Rules.hatchToast(Config, "Ava", "thunder_ray")))
		t.expect(fired[1].item == "Thunder Ray" and fired[1].rarity == "Legendary")
		t.expect(
			not RewardFx.toast(remote, rarities, Rules.hatchToast(Config, "Ava", "puff_sprite"))
		)
		t.expect(#fired == 1 and RewardFx.revealSeconds(rarities, "Legendary") > 0)
	end)

	t.test("pet index: one set per rarity, and a full set boosts the pet multiplier", function()
		local sets = Rules.sets(Config)
		t.expect(#sets == 3 and sets[1].name == "Common" and #sets[1].items == 2)
		t.expect(sets[3].bonus == "+25% Breeze", sets[3].bonus)
		local data = Rules.defaults(Config)
		data.inventory = { a = { id = "puff_sprite" } }
		t.expect(Rules.setBonus(Config, data) == 0, "half a set")
		data.inventory.b = { id = "leaf_glider" }
		data.inventory.c = { id = "thunder_ray" }
		t.expect(Rules.setBonus(Config, data) == 0.5, "Common and Legendary complete")
		local total = Multipliers.total(Rules.stack(Config, data, {}, 0))
		t.expect(math.abs(total - 1.5) < 1e-9, `sets ride the pet source, got {total}`)
	end)

	t.test("a global critter sits in every egg but never in pity (#888)", function()
		local config = table.clone(Config)
		config.collection = table.clone(Config.collection)
		config.collection.rarities = table.clone(Config.collection.rarities)
		config.collection.collectibles = table.clone(Config.collection.collectibles)
		table.insert(config.collection.rarities, { name = "Impossible", weight = 0.0001 })
		table.insert(config.collection.collectibles, {
			id = "million_feather",
			name = "The Millionth Feather",
			rarity = "Impossible",
			value = 1000000,
			bonus = 50000,
			global = true,
		})
		local meadow = Rules.eggPool(config, config.zones[1].id)
		local total = 0
		for _, rarity in meadow.rarities do
			total += rarity.weight
		end
		t.expect(math.abs(0.0001 / total - 1e-6) < 2e-8, `~one-in-a-million, got {0.0001 / total}`)
		for _, eggId in { config.zones[1].id, config.zones[#config.zones].id } do
			local pool = Rules.eggPool(config, eggId)
			local inPool = false
			for _, item in pool.collectibles do
				inPool = inPool or item.id == "million_feather"
			end
			t.expect(inPool, `global critter in {eggId}'s pool`)
			t.expect(pool.rarities[#pool.rarities].name == "Impossible", "its rarity is disclosed")
		end
		local pity = Rules.pityPool(config, config.zones[1].id)
		for _, item in pity.collectibles do
			t.expect(item.id ~= "million_feather", "pity never lifts the million")
		end
		for _, rarity in pity.rarities do
			t.expect(rarity.name ~= "Impossible", "empty rarity drops out of pity")
		end
		local data = Rules.defaults(config)
		data.inventory = { f = { id = "million_feather" } }
		t.expect(Rules.indexCount(config, data) == 1, "one Index entry, not twelve")
	end)

	t.test("index milestones: distinct critters pay breeze and slots at each threshold", function()
		local config = table.clone(Config)
		config.collection = table.clone(Config.collection)
		config.collection.milestones =
			{ { at = 1, breeze = 0.1, slots = 1 }, { at = 3, breeze = 0.2, slots = 1 } }
		local data = Rules.defaults(Config)
		data.inventory = { a = { id = "puff_sprite" }, dup = { id = "puff_sprite" } }
		t.expect(Rules.indexCount(config, data) == 1, "a duplicate id counts once")
		local ms = Rules.indexMilestones(config, data)
		t.expect(ms[1].hit and not ms[2].hit, "only the first milestone hit")
		t.expect(Rules.indexBreeze(config, data) == 0.1 and Rules.indexSlots(config, data) == 1)
		data.inventory.b = { id = "leaf_glider" }
		data.inventory.c = { id = "gale_moth" }
		t.expect(
			math.abs(Rules.indexBreeze(config, data) - 0.3) < 1e-9
				and Rules.indexSlots(config, data) == 2
		)
		t.expect(
			Rules.equipSlots(config, 0, 0, Rules.indexSlots(config, data))
				== Config.inventory.slots + 2
		)
		local stack = Rules.stack(config, data, {}, 0)
		t.expect(
			math.abs(stack.index[1] - 0.3) < 1e-9,
			`milestones are their own group, got {stack.index[1]}`
		)
		local none = table.clone(config)
		none.collection = table.clone(config.collection)
		none.collection.milestones = nil
		-- Fresh data: indexSlots keeps a save's sticky peak (#888), and `data` earned 2.
		t.expect(
			Rules.indexBreeze(none, data) == 0
				and Rules.indexSlots(none, { inventory = data.inventory }) == 0,
			"no milestones, no buffs"
		)
		local line = Rules.indexMilestoneLine(Config, { at = 25, breeze = 0.1, slots = 1 }, 12)
		t.expect(line == "Index 12/25: +10% Breeze · +1 critter slot", line)
		t.expect(
			Rules.indexMilestoneLine(Config, { at = 25, breeze = 0.1, slots = 1 }, 30)
				== "Index 25/25: +10% Breeze · +1 critter slot",
			"progress caps at the milestone"
		)
		t.expect(
			Rules.indexMilestoneLine(Config, { at = 50, slots = 2 }, 0)
				== "Index 0/50: +2 critter slots",
			"a slots-only milestone drops the breeze part"
		)
	end)

	t.test("events run on the LiveEvents schedule: Gust Hour and weekend breeze", function()
		local LiveEvents = require("../packages/framework/src/LiveEvents")
		local monday = 1798416000 -- Monday 2026-12-28 00:00 UTC
		t.expect(#LiveEvents.validate(Rules.schedule(LiveEvents, monday + 90)) == 0)
		t.expect(table.concat(Rules.eventBonuses(LiveEvents, monday + 90), ",") == "1", "gust")
		t.expect(#Rules.eventBonuses(LiveEvents, monday + 700) == 0, "a quiet weekday minute")
		local saturday = monday - 2 * 86400 + 700
		t.expect(table.concat(Rules.eventBonuses(LiveEvents, saturday), ",") == "0.5", "weekend")
		t.expect(#Rules.eventBonuses(LiveEvents, saturday - 600) == 2, "both at once on a weekend")
	end)

	t.test("HUD slots fit every screen with no overlap or clipped text (#722)", function()
		local Fit = require("../packages/framework/src/device/Fit")
		local GoalRail = require("../packages/framework/src/GoalRail")
		local Slots = require("../templates/simulator/src/shared/Slots")
		-- Landscape screens only: the game is locked to them (shared/Orientation, Persia 12-27).
		local orientation = require("../templates/simulator/src/shared/Orientation")
		t.expect(orientation == "landscape", "the simulator turns with the device, landscape only")
		local findings = Fit.audit(Slots, orientation)
		t.expect(#findings == 0, table.concat(findings, "; "))
		for name, slot in Slots do
			t.expect(slot.text ~= nil, `{name} is measured, so Fit sees overlap and clipping`)
		end
		-- One goal line, the next thing to do (#778); the rail never shows more than it holds.
		t.expect(Slots.goals.count >= 1 and Slots.goals.count <= GoalRail.MAX_SLOTS, "goal slots")
		t.expect(Slots.train.tap and Slots.train.size[2] >= 0.14, "Train is the big button")
		-- The rail's longest line in the sample game fits what the slot declares. The bar shows
		-- the goal text alone (one goal; the fill is the progress), so that is what must fit.
		local longest = 0
		for _, balance in { 0, 999, 1e6, 1e9 } do
			for rebirths = 0, 3 do
				local seen = { balance = balance, rebirths = rebirths, unlocked = {}, pets = {} }
				seen.hatched, seen.upgrade = 0, rebirths * 10
				for _, goal in Rules.goals(Config, seen) do
					longest = math.max(longest, #goal.text)
				end
			end
		end
		t.expect(longest > 0 and longest <= Slots.goals.text[1], `goal line of {longest}`)
	end)

	t.test("Shop and Index menus open their panels one at a time (#722)", function()
		local fs = require("@lune/fs")
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(
			string.find(client, "Panels.exclusive(roots,", 1, true),
			"every panel starts closed"
		)
		for _, menu in { "shop", "pets" } do
			t.expect(string.find(client, `Panels.toggle(roots, "{menu}")`, 1, true), `{menu} menu`)
		end
		local Slots = require("../templates/simulator/src/shared/Slots")
		for _, gone in { "upgrade", "egg", "rebirth", "prevZone", "pets", "odds", "board", "top" } do
			t.expect(Slots[gone] == nil, `{gone} lives in a menu panel, not on the HUD`)
		end
	end)

	t.test("notices share one measured line under the hint, never a popup (#722)", function()
		local fs = require("@lune/fs")
		local Slots = require("../templates/simulator/src/shared/Slots")
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(Slots.hint.text and Slots.notice.text, "both lines are measured by Fit")
		t.expect(not string.find(client, "RewardFx.pop(", 1, true), "no popup over play")
		-- The mount may take extra options (U4's pauseAttr, #1761); the pin is the Fit slot.
		t.expect(
			string.find(
				client,
				"Fit.apply%(OnboardingHint%.mount%(gui, player[^)]*%), Slots.hint%)"
			)
		)
		local _, notes = string.gsub(client, 'note%(%s*"%a+",', "")
		t.expect(notes >= 6, `every notice goes through note(), got {notes}`)
	end)

	t.test("on join only the core loop shows; menus open one panel at a time (#722)", function()
		local fs = require("@lune/fs")
		local Slots = require("../templates/simulator/src/shared/Slots")
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local taps = {}
		for name, slot in Slots do
			-- afk slots belong to the AFK place's own HUD (#972), dune slots to the dune
			-- place's (#1017), never the main game's; dive slots show only mid-dive (#1167),
			-- and the Defence edge HUD only while a run is joined (#1611).
			if
				slot.tap
				and not slot.afk
				and not slot.dune
				and not slot.dive
				and not slot.defence
			then
				table.insert(taps, name)
			end
		end
		-- #778: Train and the four menus in the left column; #1206 gathers Rebirth, Quests
		-- (#849) and Journey (#852 lane E) into the right-hand action stack; Fit holds each to
		-- 44 pt, and shared/ActionStack each of the stack's tiles.
		table.sort(taps)
		local want = "actionStack,perksButton,petsButton,sessionButton,shopButton,train"
		t.expect(table.concat(taps, ",") == want, table.concat(taps, ","))
		-- Shop, Index, Spin and Settings, plus Codes: Persia asked for a top-bar Codes button
		-- on 12-27 so codes are found without opening Settings (#1628), and Play: "there should
		-- be a way to access all the minigames from our gui too" (Persia, 12-27, #1562).
		local _, menus = string.gsub(client, 'id = "menu:%a+"', "")
		t.expect(menus == 6, `at most 6 menu buttons, got {menus}`)
		for _, mount in { "AccessibilityPanel", "StreakPanel" } do
			local call = string.match(client, `{mount}%.mount%(([^\n]+)`) or ""
			local host = string.match(client, "local host = ([^\n]+)") or ""
			t.expect(
				string.find(call .. host, "menu = true", 1, true),
				`{mount} opens from the menu, not its own button`
			)
		end
		-- The leaderboards card (#1210) is a menu card: LeaderMount binds with menu = true.
		local leaders = fs.readFile("templates/simulator/src/client/ui/LeaderMount.luau")
		t.expect(string.find(client, "ui.LeaderMount).mount(", 1, true), "leaderboards mount")
		t.expect(string.find(leaders, "\t\tmenu = true,\n\t}, function(state", 1, true), "menu")
		t.expect(string.find(client, "Panels.exclusive(roots,", 1, true), "one panel at a time")
	end)

	t.test("the skin gives every node one font, scale and corner, white on dark (#722)", function()
		local Skin = require("../templates/simulator/src/shared/Skin")
		local Style = require("../packages/framework/src/Style")
		local function node(class: string, props: { [string]: any }?): any
			local n: any =
				{ _class = class, ClassName = class, _kids = {}, BackgroundColor3 = Skin.GREY }
			for k, v in props or {} do
				n[k] = v
			end
			function n:IsA(c: string)
				return self._class == c or (c == "GuiButton" and self._class == "TextButton")
			end
			function n:FindFirstChildOfClass(c: string)
				for _, kid in self._kids do
					if kid._class == c then
						return kid
					end
				end
				return nil
			end
			return n
		end
		local env = {
			new = function(class: string, parent: any)
				local kid = node(class, { MinTextSize = 1 })
				table.insert(parent._kids, kid)
				return kid
			end,
			color = function(hex: string)
				return hex
			end,
			hex = function(v: string)
				return v
			end,
		}
		for _, name in { "classic", "anime" } do
			local style = Style.get(name)
			local look = {
				font = style.font,
				corner = Style.corner(style),
				title = Style.text(style, "title"),
			}
			local button, label, frame = node("TextButton"), node("TextLabel"), node("Frame")
			local status = node("TextLabel", { BackgroundColor3 = "ffd23c" })
			local panelCorner = node("UICorner", { CornerRadius = 8 })
			table.insert(frame._kids, panelCorner) -- a framework panel's own corner
			for _, n in { button, label, frame, status } do
				Skin.apply(n, look, env)
				t.expect(n:FindFirstChildOfClass("UICorner").CornerRadius == look.corner, name)
			end
			t.expect(panelCorner.CornerRadius == look.corner, `{name}: existing corners follow`)
			t.expect(
				button.BackgroundColor3 == Skin.BUTTON and label.BackgroundColor3 == Skin.PANEL
			)
			t.expect(frame.BackgroundColor3 == Skin.PANEL, "no default grey frames")
			t.expect(status.BackgroundColor3 == "ffd23c", "status colours stay")
			local fit = label:FindFirstChildOfClass("UITextSizeConstraint")
			t.expect(
				label.Font == style.font and fit.MinTextSize == 14 and fit.MaxTextSize == look.title
			)
		end
	end)

	t.test("skin text contrasts at least 4.5:1 with its surfaces (#722)", function()
		local Skin = require("../templates/simulator/src/shared/Skin")
		local function luminance(hex: string): number
			local sum = 0
			for i, w in { 0.2126, 0.7152, 0.0722 } do
				local c = (tonumber(hex:sub(2 * i - 1, 2 * i), 16) :: number) / 255
				c = if c <= 0.03928 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
				sum += w * c
			end
			return sum
		end
		for _, surface in { Skin.BUTTON, Skin.PANEL } do
			local ratio = (luminance(Skin.INK) + 0.05) / (luminance(surface) + 0.05)
			t.expect(ratio >= 4.5, `white on {surface} is {ratio}:1`)
		end
	end)

	t.test("every menu opens by key and pad as well as its icon (#722)", function()
		local fs = require("@lune/fs")
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local taken =
			{ F3 = true, ButtonL1 = true, F4 = true, ButtonY = true, L = true, ButtonX = true }
		for _, menu in { "shop", "index" } do
			local keys = Rules.MENU_KEYS[menu]
			t.expect(keys and #keys == 2 and Rules.MENU_TEXT[menu], `{menu} has a key and a pad`)
			for _, key in keys do
				t.expect(not taken[key], `{key} is bound once`)
				taken[key] = true
			end
		end
		for _, mount in { "AccessibilityPanel", "StreakPanel" } do
			local call = string.match(client, `{mount}%.mount%(([^\n]+)`) or ""
			local host = string.match(client, "local host = ([^\n]+)") or ""
			local passed = if string.find(call, ", host)", 1, true) then host else call
			t.expect(
				string.find(passed, "cas = ContextActionService", 1, true),
				`{mount} binds keys`
			)
		end
		local leaders = fs.readFile("templates/simulator/src/client/ui/LeaderMount.luau")
		t.expect(
			string.find(leaders, "Actions.bind(ContextActionService,", 1, true)
				and string.find(leaders, "Enum.KeyCode.ButtonX", 1, true),
			"the leaderboards card binds a key and a pad (#1210)"
		)
		t.expect(string.find(client, "Rules.MENU_KEYS[menu]", 1, true), "Shop and Index bind")
		t.expect(
			string.find(client, "\t\tmenu = true,\n\t}, function(state)", 1, true),
			"no CAS buttons"
		)
	end)

	t.test("the paper look's journey follows the kite kit (#852 C, #1205)", function()
		local fs = require("@lune/fs")
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(
			string.find(client, "local view = require(script.ui.ZoneRoute).new(env, {", 1, true)
				and string.find(client, "table.insert(windSways.cards, view.step)", 1, true)
				and string.find(client, "env.zoneRoute(balance)", 1, true),
			"the zone bar is the kite route (#1205), on the wind loop, fed by refreshPrices"
		)
		t.expect(
			string.find(client, "path, pathSet = PaperUi.journeyPath", 1, true),
			"the journey card is a winding string"
		)
		t.expect(
			string.find(client, "claimRemote:FireServer()", 1, true),
			"the kite Claim fires ClaimJourney"
		)
		t.expect(
			string.find(client, "Rules.HUD_TEXT.allZones", 1, true),
			"the done line comes from the string table"
		)
	end)
end
