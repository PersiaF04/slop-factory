-- Sample config for the collector template ("Goober Grotto", an original theme).
-- All characters are invented for this project. Product and pass ids are placeholders.

return {
	name = "Goober Grotto",
	saveVersion = 1,
	currencies = { "Coins", "Gems" },
	collection = {
		rarities = {
			{ name = "Common", weight = 70 },
			{ name = "Rare", weight = 25 },
			{ name = "Mythic", weight = 5 },
		},
		collectibles = {
			{ id = "pebblekin", name = "Pebblekin", rarity = "Common", value = 1, bonus = 0 },
			{ id = "noodlefox", name = "Noodlefox", rarity = "Common", value = 2, bonus = 0 },
			{ id = "mossbean", name = "Mossbean", rarity = "Rare", value = 8, bonus = 0 },
			{ id = "crumb_king", name = "Crumb King", rarity = "Mythic", value = 60, bonus = 0 },
		},
	},
	buy = { currency = "Coins", cost = 100 },
	inventory = { capacity = 30, slots = 4 },
	income = { perSecond = 1 },
	steal = {
		chance = { Common = 0.6, Rare = 0.4, Mythic = 0.2 },
		defencePerLevel = 0.05,
		minChance = 0.05,
		cooldown = 30,
		revengeWindow = 300,
	},
	defence = { maxLevel = 5, baseCost = 200, growth = 2 },
	lock = { cost = 500, seconds = 60 },
	starter = { currency = "Coins", amount = 150, collectible = "pebblekin" },
	monetization = {
		products = {
			{ id = 1, name = "Coin Pack", grant = { currency = "Coins", amount = 5000 } },
		},
		passes = {
			{ id = 2, name = "Extra Slots", perk = { slots = 2 } },
			{ id = 3, name = "Mega Slots", perk = { slots = 4 } },
		},
	},
}
