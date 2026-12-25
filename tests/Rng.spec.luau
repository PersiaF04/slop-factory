local Analytics = require("../packages/framework/src/Analytics")
local Catalogue = require("../packages/framework/src/Catalogue")
local fs = require("@lune/fs")
local Collectibles = require("../packages/framework/src/Collectibles")
local RandomPolicy = require("../packages/framework/src/RandomPolicy")
local Odds = require("../packages/framework/src/Odds")
local Config = require("../templates/rng/src/shared/Config")
local Rules = require("../templates/rng/src/shared/Rules")

local POOLS = {
	all = Collectibles.new(Config.collection),
	pity = Collectibles.new(Rules.pitySpec(Config)),
}

local function never()
	return false
end

local function rolls(data, luck: number, count: number): { [string]: number }
	local counts = {}
	for _ = 1, count do
		local item = Rules.roll(Config, POOLS, data, function(pool)
			return Odds.roll(pool, luck, math.random)
		end)
		counts[item.rarity] = (counts[item.rarity] or 0) + 1
	end
	return counts
end

return function(t)
	t.test("odds are published as 1 in N and luck shifts them toward rare", function()
		Catalogue.new(Config.monetization, {})
		local rows = Rules.oneIn(Odds.weights(Config.collection.rarities, 1))
		t.expect(rows[1].text == "Common 1 in 2" and rows[5].text == "Mythic 1 in 200")
		local lucky = Rules.oneIn(Odds.weights(Config.collection.rarities, 2))
		t.expect(lucky[5].n == 140 and lucky[4].n == 28, "luck x2 boosts all but Common")
	end)

	t.test("rolls follow the published odds", function()
		math.randomseed(7)
		local counts = rolls(Rules.defaults(), 1, 20000)
		t.expect(math.abs(counts.Common - 12000) < 400 and math.abs(counts.Rare - 1800) < 200)
		t.expect(math.abs(counts.Mythic - 100) < 45, `Mythic {counts.Mythic}`)
	end)

	t.test("pity guarantees the pity rarity on the after-th dry roll", function()
		local data = Rules.defaults()
		local commons = POOLS.all.byRarity.Common
		for _ = 1, Config.pity.after - 1 do
			Rules.roll(Config, POOLS, data, function(pool)
				t.expect(pool == POOLS.all, "early rolls use the full pool")
				return commons[1]
			end)
		end
		t.expect(data.dry == Config.pity.after - 1 and data.index.dust_mote == 59)
		local item = Rules.roll(Config, POOLS, data, function(pool)
			return Odds.roll(pool, 1, math.random)
		end)
		t.expect(Rules.rank(Config, item.rarity) >= 4 and data.dry == 0, item.rarity)
		local onlyRare = Collectibles.new(Rules.pitySpec(Config))
		t.expect(#onlyRare.rarities == 2 and onlyRare.byId.dust_mote == nil)
		local half = table.clone(Config)
		half.pity = { rarity = "Epic", after = 0.5 }
		t.expect(not pcall(Rules.pitySpec, half), "pity.after must be a whole number")
		math.randomseed(11)
		local long = Rules.defaults()
		rolls(long, 1, 5000)
		t.expect(long.dry < Config.pity.after, "the dry streak never reaches pity.after")
	end)

	t.test("potions stack, passes multiply, luck is capped and potions expire", function()
		local data = Rules.defaults()
		t.expect(Rules.luck(Config, data, 0, never) == 1)
		Rules.grantPotion(Config, data, 0, false)
		Rules.grantPotion(Config, data, 10, false)
		t.expect(Rules.luck(Config, data, 20, never) == 3)
		local charm = function(id)
			return id == 43
		end
		t.expect(Rules.luck(Config, data, 20, charm) == 6, "(1 + 2) x 2")
		for _ = 1, 5 do
			Rules.grantPotion(Config, data, 20, false)
		end
		t.expect(Rules.luck(Config, data, 20, charm) == Config.luck.max, "capped")
		t.expect(Rules.luck(Config, data, 305, never) == 6 and #data.potions == 6)
		t.expect(Rules.luck(Config, data, 400, never) == 1 and #data.potions == 0)
	end)

	t.test("rolls are paced by the server clock and auto-roll needs the pass", function()
		t.expect(Rules.ready(Config, nil, 0) and not Rules.ready(Config, 10, 10.5))
		t.expect(Rules.ready(Config, 10, 11))
		local auto = function(id)
			return id == 42
		end
		t.expect(Rules.autoRolls(Config, true, auto) and not Rules.autoRolls(Config, false, auto))
		t.expect(not Rules.autoRolls(Config, true, never), "switched on without the pass")
	end)

	t.test("restricted players cannot be granted a luck potion and fail closed", function()
		local policy = RandomPolicy.new(function(player)
			return { ArePaidRandomItemsRestricted = player.restricted }
		end)
		local data = Rules.defaults()
		t.expect(not Rules.grantPotion(Config, data, 0, policy.restricted({ restricted = true })))
		t.expect(not Rules.grantPotion(Config, data, 0, nil), "no answer counts as restricted")
		local broken = RandomPolicy.new(function()
			error("PolicyService down")
		end)
		t.expect(not Rules.grantPotion(Config, data, 0, broken.restricted({})))
		t.expect(#data.potions == 0 and Rules.luck(Config, data, 1, never) == 1)
		t.expect(Rules.grantPotion(Config, data, 0, policy.restricted({ restricted = false })))
		t.expect(#data.potions == 1, "unrestricted players still get it")
		local actions = Rules.actions(Config, function()
			return 0
		end, function(player)
			return player.restricted
		end)
		t.expect(
			not actions.potion({ restricted = true }, data) and #data.potions == 1,
			"receipt path"
		)
		t.expect(actions.potion({ restricted = false }, data) and #data.potions == 2)
		local server = fs.readFile("templates/rng/src/server/init.server.luau")
		t.expect(string.find(server, "policy.restricted(player)", 1, true) ~= nil)
		local client = fs.readFile("templates/rng/src/client/init.client.luau")
		t.expect(string.find(client, "PotionRestricted", 1, true) ~= nil, "client hides it")
	end)

	t.test("a Robux luck potion makes the roll a paid source with boosted odds", function()
		t.expect(Rules.rollSources(Config)[1].paid, "worst case without a player")
		t.expect(Rules.rollSources(Config, true)[1].paid)
		local free = Rules.rollSources(Config, false)
		t.expect(#free == 1 and not free[1].paid and free[1].name == "Wisp RNG")
		local unsold = table.clone(Config)
		unsold.monetization = { products = {}, passes = Config.monetization.passes }
		t.expect(not Rules.rollSources(unsold, true)[1].paid, "no potion product, free rolls")
		local boosted = Odds.rows(Odds.weights(Config.collection.rarities, 2))
		local total = 0
		for _, row in boosted do
			total += row.hundredths
		end
		local plain = Odds.rows(Odds.weights(Config.collection.rarities, 1))
		t.expect(total == 10000 and boosted[5].hundredths > plain[5].hundredths)
	end)

	t.test("the server only logs documented analytics events", function()
		local server = fs.readFile("templates/rng/src/server/init.server.luau")
		for name in string.gmatch(server, 'analytics%.custom%(%w+, "(%w+)"') do
			t.expect(table.find(Analytics.CUSTOM, name), `undocumented event {name}`)
		end
		for name in string.gmatch(server, 'analytics%.onboarding%(%w+, "(%w+)"') do
			t.expect(table.find(Analytics.ONBOARDING, name), `unknown onboarding step {name}`)
		end
	end)

	t.test("players wear their best wisp and can only equip rolled ones", function()
		local data = Rules.defaults()
		local byId = POOLS.all.byId
		t.expect(not Rules.equip(data, "void_halo"), "never rolled")
		for _, id in { "dew_spark", "dust_mote", "tide_lantern", "moth_glow" } do
			data.index[id] = 1
			if Rules.better(Config, POOLS.all, data, byId[id]) then
				Rules.equip(data, id)
			end
		end
		t.expect(data.equipped == "tide_lantern", data.equipped)
		t.expect(Rules.equip(data, "dust_mote") and not Rules.equip(data, "dust_mote"))
		t.expect(not Rules.better(Config, POOLS.all, data, byId.dew_spark), "same rank and value")
		t.expect(Rules.glow(Config, "Mythic")[1] == 255 and Rules.glow(Config, "Common")[1] == 200)
	end)

	t.test("the HUD shows luck, pity progress and hides unrolled wisps", function()
		t.expect(Rules.status(Config, 2, 12) == "Luck x2  Pity 12/60")
		local crown = POOLS.all.byId.ember_crown
		t.expect(Rules.entry(crown, nil, nil) == "??? (Epic)")
		t.expect(
			Rules.rolled(crown) == "You rolled Ember Crown (Epic)!" and Rules.TEXT.roll == "Roll"
		)
		t.expect(Rules.entry(crown, 3, "ember_crown") == "* Ember Crown x3")
		t.expect(Rules.entry(crown, 1, "dust_mote") == "Ember Crown x1")
	end)

	t.test("only rolls at 1% base odds or rarer are announced to the server", function()
		t.expect(Rules.announces(Config, "Mythic"), "1 in 200")
		t.expect(not Rules.announces(Config, "Epic"), "1 in 40 would flood the chat")
		t.expect(not Rules.announces(Config, "Common"))
		local halo = POOLS.all.byId.void_halo
		t.expect(Rules.announce("Nova", halo) == "Nova rolled Void Halo (Mythic)!")
	end)

	t.test("the HUD always shows a next goal under 2 minutes and a longer one", function()
		local short, long = Rules.goals(Config, {}, 0)
		t.expect(short == "Roll your first wisp" and long == "Index 0/6: find them all")
		short, long = Rules.goals(Config, { dust_mote = 1 }, 1)
		t.expect(short == "Next: find Dew Spark (1 in 2)" and long == "Index 1/6: find them all")
		local index = { dust_mote = 3, dew_spark = 1, moth_glow = 2, tide_lantern = 1 }
		index.ember_crown = 1
		short, long = Rules.goals(Config, index, 12)
		t.expect(short == "Epic or rarer in 48 rolls", "Mythic is 1 in 200: pity is nearer")
		index.void_halo = 1
		short, long = Rules.goals(Config, index, 0)
		t.expect(long == "Roll every wisp x2: 2/6", long)
		for id in index do
			index[id] = 2
		end
		short, long = Rules.goals(Config, index, 0)
		t.expect(long == "Roll every wisp x4: 0/6", long)
		t.expect(Rules.goalLines(Config, {}, 0) == "Roll your first wisp\nIndex 0/6: find them all")
	end)
end
