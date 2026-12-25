local Analytics = require("../packages/framework/src/Analytics")
local Catalogue = require("../packages/framework/src/Catalogue")
local fs = require("@lune/fs")
local Collectibles = require("../packages/framework/src/Collectibles")
local LiveOps = require("../packages/framework/src/LiveOps")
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
		Rules.grantPotion(Config, data, 0)
		Rules.grantPotion(Config, data, 10)
		t.expect(Rules.luck(Config, data, 20, never) == 3)
		local charm = function(id)
			return id == 43
		end
		t.expect(Rules.luck(Config, data, 20, charm) == 6, "(1 + 2) x 2")
		for _ = 1, 5 do
			Rules.grantPotion(Config, data, 20)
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

	t.test("a Robux potion makes the roll a paid random item (#320)", function()
		local sources = Rules.rollSources(Config)
		t.expect(#sources == 1 and sources[1].paid and sources[1].name == "Wisp RNG", "static gate")
		t.expect(Rules.potionProduct(Config).id == 41)
		local data = { potions = { 300 } }
		t.expect(Rules.rollSources(Config, data, 100)[1].paid, "potion active")
		t.expect(not Rules.rollSources(Config, data, 300)[1].paid, "potion expired")
		local free = table.clone(Config)
		free.monetization = { products = {}, passes = Config.monetization.passes }
		t.expect(not Rules.rollSources(free)[1].paid and not Rules.potionProduct(free))
	end)

	t.test("the odds board shows 1 in N and exact percentages at boosted luck", function()
		local weights = Odds.weights(Config.collection.rarities, 2)
		local board = Rules.board(Odds.rows(weights), Rules.oneIn(weights))
		local total = 0
		for _, row in Odds.rows(weights) do
			total += row.hundredths
		end
		t.expect(total == 10000 and #board == #Config.collection.rarities)
		t.expect(string.match(board[1], "^Common 1 in %d+ %(%d+%.%d%d%%%)$"), board[1])
	end)

	t.test("restricted players can't be prompted for or granted a potion", function()
		local server = fs.readFile("templates/rng/src/server/init.server.luau")
		local client = fs.readFile("templates/rng/src/client/init.client.luau")
		t.expect(string.find(server, 'GetAttribute("PotionRestricted") == false', 1, true), "grant")
		local refuse = Rules.actions(Config, function()
			return 10
		end, function()
			return false
		end)
		local data = Rules.defaults()
		t.expect(refuse.potion({}, data) == false and #data.potions == 0, "refused grant")
		t.expect(string.find(server, "if potion and not restricted then", 1, true), "prompt")
		t.expect(string.find(client, "remotes.BuyPotion:FireServer()", 1, true), "client asks")
		t.expect(
			string.find(
				client,
				'b.Visible = player:GetAttribute("PotionRestricted") == false',
				1,
				true
			),
			"button hidden unless allowed"
		)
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
		t.expect(
			Rules.goalLines(Config, {}, 0)
				== "Roll your first wisp\nIndex 0/6: find them all\nSet Common 0/2: +10% luck (now +0% luck)"
		)
	end)

	t.test("each streak day's claim grants free potions, once", function()
		local data, day = Rules.defaults(), 86400
		local clock = 10 * day
		local now = function()
			return clock
		end
		local live = LiveOps.new({
			config = Rules.liveops({ events = {} }, Config.returns), -- a generated game's block
			saves = {
				get = function()
					return data
				end,
			},
			economy = Rules.potionWallet(Config, now),
			multipliers = {},
			store = {
				GetAsync = function()
					return nil
				end,
			},
			clock = now,
		})
		t.expect(live.claim(nil) and #data.potions == 1, "day 1")
		clock += 3600
		t.expect(not live.claim(nil) and #data.potions == 1, "same day")
		for k = 2, 7 do
			clock = (9 + k) * day
			live.claim(nil)
		end
		t.expect(Rules.luck(Config, data, 16 * day + 60, never) == 6, "capped at luck.max")
		t.expect(data.daily.streak == 7 and #data.potions == 5, "day 7 is the big one")
		clock = 19 * day
		t.expect(live.claim(nil) and data.daily.streak == 1, "a missed day restarts")
		t.expect(Rules.streak(7, 5) == "Day 7 streak: 5 free Luck Potions!")
		t.expect(Rules.streak(1, 1) == "Day 1 streak: 1 free Luck Potion!")
	end)
end
