local Economy = require("../packages/framework/src/Economy")
local LiveOps = require("../packages/framework/src/LiveOps")
local FriendBonus = require("../packages/framework/src/FriendBonus")
local Config = require("../templates/raise/src/shared/Config")
local Rules = require("../templates/raise/src/shared/Rules")

local function full()
	return { hunger = 100, mood = 100, energy = 100 }
end

return function(t)
	t.test("stats decay per minute online, down to zero", function()
		local stats = full()
		Rules.decay(Config, stats, 600, false)
		t.expect(stats.hunger == 80 and stats.mood == 85 and stats.energy == 90)
		Rules.decay(Config, stats, 24 * 3600, false)
		t.expect(stats.hunger == 0 and stats.mood == 0 and stats.energy == 0)
		local fresh = {}
		Rules.decay(Config, fresh, -60, false)
		t.expect(fresh.hunger == 100, "missing stats start full; a backwards clock decays nothing")
	end)

	t.test("offline decay is capped in time and floored", function()
		local stats = full()
		Rules.decay(Config, stats, 3600, true)
		t.expect(stats.hunger == 20 and stats.mood == 20 and stats.energy == 40)
		local week = { hunger = 100, mood = 100, energy = 100 }
		Rules.decay(Config, week, 7 * 24 * 3600, true)
		t.expect(week.energy == 20, "a week offline costs no more than the cap")
		local low = { hunger = 5, mood = 50, energy = 100 }
		Rules.decay(Config, low, 600, true)
		t.expect(low.hunger == 5 and low.mood == 35, "a stat below the floor stays put")
		local capped = { hunger = 100, mood = 100, energy = 100 }
		Rules.decay(Config, capped, 9 * 3600, true)
		t.expect(capped.energy == 20 and Config.care.offline.seconds == 8 * 3600)
	end)

	t.test("a new stage is a milestone moment, evolving an evolution, a release neither", function()
		local data = Rules.defaults(Config)
		local baby = Rules.view(Config, data)
		data.growth = Config.stages[2].growth
		local grown = Rules.view(Config, data)
		t.expect(Rules.promoMoment(Rules.moments(Config, baby, grown), data) == "milestone")
		t.expect(Rules.promoMoment(Rules.moments(Config, grown, grown), data) == nil)
		t.expect(Rules.promoMoment(Rules.moments(Config, nil, grown), data) == nil, "first view")
		data.growth = Config.evolutions.growth
		local evolved = Rules.evolve(Config, data)
		local final = Rules.view(Config, data)
		t.expect(
			evolved and Rules.promoMoment(Rules.moments(Config, grown, final), data) == "evolution"
		)
		t.expect(Rules.release(Config, data))
		local released = Rules.moments(Config, final, Rules.view(Config, data))
		t.expect(Rules.promoMoment(released, data) == nil, "a release is not a moment")
	end)

	t.test("stages follow growth thresholds", function()
		t.expect(Rules.stage(Config, 0).id == "baby" and Rules.stage(Config, 99).id == "baby")
		t.expect(Rules.stage(Config, 100).id == "teen" and Rules.stage(Config, 399).id == "teen")
		t.expect(Rules.stage(Config, 400).id == "adult" and Rules.stage(Config, 5000).id == "adult")
	end)

	t.test("evolution branches on the most-cared stat, once", function()
		local data = { growth = 999, cared = { hunger = 3, mood = 9, energy = 9 } }
		t.expect(Rules.evolve(Config, data) == nil and Rules.form(Config, data).id == "adult")
		data.growth = 1000
		t.expect(Rules.evolve(Config, data).id == "jolly_puff", "a mood/energy tie goes to mood")
		data.cared.energy = 50
		t.expect(Rules.evolve(Config, data) == nil and Rules.form(Config, data).id == "jolly_puff")
		t.expect(Rules.branch(Config, {}).id == "glutton_puff", "no care at all: first branch")
		t.expect(Rules.branch(Config, { energy = 1 }).id == "storm_puff")
	end)
	t.test("shop items cost coins, restore a stat and count as care", function()
		local economy = Economy.new(Config.currencies)
		local data = { currencies = { Coins = 25 }, stats = { hunger = 90 }, cared = {} }
		t.expect(Rules.care(Config, economy, nil, data, "sunberry"))
		t.expect(
			data.stats.hunger == 100 and data.cared.hunger == 1 and data.currencies.Coins == 15
		)
		local ok, reason = Rules.care(Config, economy, nil, data, "cloud_pillow")
		t.expect(not ok and reason == "not enough Coins" and data.cared.energy == nil)
		t.expect(not Rules.care(Config, economy, nil, data, "golden_apple"), "unknown item")
	end)

	t.test("growth needs every stat above the threshold; the pass speeds it", function()
		local data = { growth = 0, stats = full(), cared = { energy = 1 } }
		Rules.grow(Config, data, 60, 1)
		t.expect(data.growth == 40)
		Rules.grow(Config, data, 60, 2)
		t.expect(data.growth == 120)
		data.stats.mood = 49
		Rules.grow(Config, data, 600, 1)
		t.expect(data.growth == 120, "a neglected stat stops growth")
		data.stats.mood, data.growth = 100, 990
		t.expect(Rules.grow(Config, data, 120, 1).id == "storm_puff" and data.evolution)
	end)

	t.test("auto care tops up for free without steering evolution", function()
		local data = { stats = { hunger = 10, mood = 80 }, cared = {} }
		Rules.autoCare(Config, data, 60)
		t.expect(data.stats.hunger == 60 and data.stats.mood == 80 and data.stats.energy == 100)
		t.expect(next(data.cared) == nil)
		local level, speed = Rules.perks(Config, function(id)
			return id == 42
		end)
		t.expect(level == 60 and speed == 1)
		level, speed = Rules.perks(Config, function()
			return true
		end)
		t.expect(level == 60 and speed == 2)
	end)

	t.test("stage-up jumps one stage, then evolves, then refills", function()
		local data = { growth = 30, stats = { hunger = 5 }, cared = { mood = 2 } }
		t.expect(Rules.stageUp(Config, data) and data.growth == 100)
		Rules.stageUp(Config, data)
		t.expect(Rules.form(Config, data).id == "adult")
		Rules.stageUp(Config, data)
		t.expect(data.evolution == "jolly_puff" and Rules.nextGrowth(Config, data) == nil)
		t.expect(Rules.stageUp(Config, data) and data.growth == 1000 and data.stats.hunger == 100)
	end)
	t.test("a tick decays, auto-cares, grows and pays by form", function()
		local data = Rules.defaults(Config)
		t.expect(data.stats.mood == 100 and data.currencies.Coins == 0 and data.evolution == nil)
		t.expect(Rules.tick(Config, data, 1000, false, 0, 1) == 0 and data.growth == 0)
		t.expect(data.updatedAt == 1000, "a fresh save only starts its clock")
		t.expect(Rules.tick(Config, data, 1090, false, 0, 1) == 3, "baby: 2 coins a minute")
		t.expect(data.stats.hunger == 97 and data.growth == 60 and data.income == 0)
		t.expect(Rules.tick(Config, data, 1100, false, 0, 1) == 0 and data.income > 0.33)
		local grown = data.growth
		Rules.tick(Config, data, 1100 + 7200, true, 0, 1)
		t.expect(data.stats.hunger == 20 and data.growth == grown, "offline: decay only, no growth")
		t.expect(Rules.tick(Config, data, 1100 + 7260, false, 60, 1) == 4, "now a teen")
		t.expect(
			data.stats.hunger == 60 and data.growth == grown + 40,
			"auto care keeps it growing"
		)
		t.expect(Rules.tick(Config, data, 1, false, 0, 1) == 0 and data.updatedAt == 1)
		data.growth, data.cared = 999, { hunger = 1 }
		local coins, evolved = Rules.tick(Config, data, 61, false, 60, 1)
		t.expect(evolved.id == "glutton_puff" and coins == 12)
		local view = Rules.view(Config, data)
		t.expect(view.formName == "Plump Puff" and view.growth == 1039 and view.nextGrowth == nil)
	end)
	t.test("the creature grows in size with each stage and its evolution", function()
		t.expect(
			Rules.scale(Config, { growth = 0 }) == 1
				and Rules.scale(Config, { growth = 100 }) == 1.5
		)
		t.expect(Rules.scale(Config, { growth = 400 }) == 2)
		t.expect(Rules.scale(Config, { growth = 1000, evolution = "storm_puff" }) == 2.5)
	end)
	t.test("the HUD growth line counts to the next stage, then says fully grown", function()
		local view = Rules.view(Config, { stats = {}, growth = 150.7, cared = {}, sanctuary = {} })
		t.expect(Rules.growthLabel(view) == "Growth 150 / 400" and view.formName == "Teen")
		view = Rules.view(
			Config,
			{ stats = {}, growth = 1000, cared = {}, sanctuary = {}, evolution = "jolly_puff" }
		)
		t.expect(Rules.growthLabel(view) == "Fully grown")
	end)

	t.test("releasing an evolved creature hatches a baby with a lasting bonus", function()
		local data = Rules.defaults(Config)
		local ok, reason = Rules.release(Config, data)
		t.expect(not ok and reason == "not evolved yet" and #data.sanctuary == 0)
		data.growth, data.evolution, data.cared = 1200, "storm_puff", { energy = 4 }
		data.stats.mood, data.currencies.Coins = 10, 300
		t.expect(Rules.view(Config, data).canRelease and Rules.legacy(Config, data) == 1)
		t.expect(Rules.release(Config, data) and data.sanctuary[1] == "storm_puff")
		t.expect(data.growth == 0 and data.evolution == nil and next(data.cared) == nil)
		t.expect(data.stats.mood == 100 and data.currencies.Coins == 300, "coins are kept")
		local view = Rules.view(Config, data)
		t.expect(view.form == "baby" and view.lineage == 1 and view.bonus == 1.25)
		t.expect(not view.canRelease and not Rules.release(Config, data), "only once per evolution")
		data.updatedAt = 1000
		t.expect(Rules.tick(Config, data, 1060, false, 0, 1) == 2 and data.income == 0.5)
		t.expect(data.growth == 50, "coins and growth x1.25")
	end)

	-- The #295 bar on the sample: first coin within 30 s, first stage-up (the first wow) within
	-- 3 minutes, the evolution and its release within one 30-minute session, care affordable.
	t.test("the sample paces to the template strength bar", function()
		local perMinute = Config.growth.perMinute
		t.expect(60 / Config.stages[1].coins <= 30, "first coin within 30 s")
		t.expect(Config.stages[2].growth / perMinute <= 3, "first stage-up within 3 minutes")
		t.expect(Config.evolutions.growth / perMinute <= 30, "evolve and release in one session")
		local upkeep = 0
		for _, item in Config.items do
			upkeep += Config.care.decay[item.stat] / item.amount * item.cost
		end
		t.expect(upkeep <= Config.stages[2].coins, "a teen earns more than its care costs")
	end)

	t.test("the HUD always shows a short and a long goal", function()
		local data = Rules.defaults(Config)
		data.stats.mood, data.growth, data.cared = 30, 70, { energy = 2 }
		local view = Rules.view(Config, data)
		t.expect(view.goal == "Bounce Ball -> mood 30" and view.longGoal == "Teen: 1 min")
		data.growth = 500
		t.expect(select(2, Rules.goals(Config, data)) == "Storm Puff: 13 min", "the steered form")
		data.evolution = "storm_puff"
		t.expect(select(2, Rules.goals(Config, data)) == Config.lineage.name)
	end)

	t.test("return hooks: an overnight share of coins and a daily streak", function()
		local data = Rules.defaults(Config)
		data.updatedAt = 1000
		local coins = Rules.tick(Config, data, 1000 + 3600, true, 0, 1)
		t.expect(coins == 12 and data.growth == 0, "baby: 2 a minute x 0.1 for an hour")
		data.updatedAt, data.sanctuary = 0, { "jolly_puff" }
		Rules.tick(Config, data, 1000, true, 0, 1)
		t.expect(Rules.tick(Config, data, 1000 + 86400, true, 0, 1) == 120, "8 h cap, x1.25")
		local day = 20447 * 86400
		local clock = day
		local live = LiveOps.new({
			config = Config.liveops,
			saves = {
				get = function()
					return data
				end,
			},
			economy = Economy.new(Config.currencies),
			multipliers = {},
			store = {
				GetAsync = function()
					return nil
				end,
			},
			clock = function()
				return clock
			end,
		})
		t.expect(live.view(nil).ready and live.view(nil).day == 1, "a fresh save claims day 1")
		t.expect(live.claim(nil))
		clock = day + 60
		t.expect(not live.claim(nil), "once a day")
		clock = day + 86400
		t.expect(live.claim(nil) and data.daily.streak == 2)
		t.expect(data.currencies.Coins == 50, "20 then 30 coins")
	end)

	t.test("co-play: friends in the server boost coins and growth", function()
		local data = Rules.defaults(Config)
		data.updatedAt = 1000
		t.expect(Rules.tick(Config, data, 1060, false, 0, 1, 0.3) == 2)
		t.expect(math.abs(data.income - 0.6) < 1e-9, "coins x1.3 with two friends")
		t.expect(math.abs(data.growth - 52) < 1e-9, "growth x1.3 too")
		local bonus = FriendBonus.new({
			perFriend = Config.social.friendBonus.perFriend,
			maxFriends = Config.social.friendBonus.maxFriends,
			isFriends = function()
				return true
			end,
		})
		local players = { "a", "b", "c", "d", "e", "f" }
		for _, p in players do
			bonus.join(p, players)
		end
		t.expect(bonus.bonus("a") == 0.6, "capped at four friends")
	end)

	t.test("the weekend event boosts from Saturday to Monday UTC", function()
		local saturday = 20449 * 86400 -- 2025-12-27, a Saturday
		t.expect(Rules.event(Config, saturday) == 0.5 and Rules.event(Config, saturday - 1) == 0)
		t.expect(Rules.event(Config, saturday + 2 * 86400 - 1) == 0.5, "all of Sunday")
		t.expect(Rules.event(Config, saturday + 2 * 86400) == 0, "over on Monday")
	end)

	t.test("dress-up: an accessory is bought once, then worn for free", function()
		local data, economy = Rules.defaults(Config), Economy.new(Config.currencies)
		data.currencies.Coins = 100
		local ok, reason = Rules.dress(Config, economy, nil, data, "raincloud_hat")
		t.expect(not ok and reason == "not enough Coins" and not data.wardrobe.raincloud_hat)
		t.expect(
			Rules.dress(Config, economy, nil, data, "petal_cape") and data.currencies.Coins == 40
		)
		t.expect(Rules.worn(Config, data).name == "Petal Cape" and data.wardrobe.petal_cape)
		data.wearing = ""
		t.expect(Rules.worn(Config, data) == nil)
		t.expect(
			Rules.dress(Config, economy, nil, data, "petal_cape") and data.currencies.Coins == 40
		)
		t.expect(Rules.view(Config, data).wearing == "petal_cape", "wearing again is free")
		t.expect(not Rules.dress(Config, economy, nil, data, "crown"), "unknown accessory")
	end)

	t.test("game-feel moments come from the change between two views", function()
		local data = Rules.defaults(Config)
		local before = Rules.view(Config, data)
		t.expect(next(Rules.moments(Config, nil, before)) == nil, "nothing on the first view")
		data.stats.hunger, data.stats.mood = 55, 48
		local after = Rules.view(Config, table.clone(data))
		local moments = Rules.moments(Config, Rules.view(Config, Rules.defaults(Config)), after)
		t.expect(moments.neglect and not moments.care and not moments.evolve)
		data.stats = { hunger = 85, mood = 48.5, energy = 100 }
		moments = Rules.moments(Config, after, Rules.view(Config, data))
		t.expect(moments.care == 30 and not moments.neglect, "a Sunberry pops +30")
		data.growth, data.wearing = 120, "petal_cape"
		moments = Rules.moments(Config, after, Rules.view(Config, data))
		t.expect(moments.evolve and moments.dress and not moments.release)
		data.sanctuary = { "jolly_puff" }
		moments = Rules.moments(Config, after, Rules.view(Config, data))
		t.expect(moments.release and not moments.evolve and moments.care == nil)
	end)
end
