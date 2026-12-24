-- Sample game config for the collector template ("Goober Grotto", an original theme).
-- All characters are invented for this project. Product and pass ids are placeholders
-- until the game's products exist on Roblox.

return {
	name = "Goober Grotto",
	saveVersion = 1,
	currencies = { "Coins", "Gems" },
	collection = {
		rarities = {
			{ name = "Common", weight = 70 },
			{ name = "Rare", weight = 25 },
			{ name = "Legendary", weight = 5 },
		},
		collectibles = {
			{ id = "pebblekin", name = "Pebblekin", rarity = "Common", value = 1, bonus = 1 },
			{ id = "noodlefox", name = "Noodlefox", rarity = "Common", value = 2, bonus = 2 },
			{ id = "crumb_king", name = "Crumb King", rarity = "Rare", value = 10, bonus = 8 },
			{
				id = "mossy_gloop",
				name = "Mossy Gloop",
				rarity = "Legendary",
				value = 100,
				bonus = 60,
			},
		},
	},
	buy = { currency = "Coins", cost = 100 },
	starter = { currency = "Coins", amount = 250, collectible = "pebblekin" },
	income = { perSecond = "bonus" },
	inventory = { capacity = 40, slots = 4 },
	monetization = {
		products = {
			{ id = 1, name = "Coin Pack", grant = { currency = "Coins", amount = 1000 } },
		},
		passes = {
			{ id = 2, name = "Extra Slots", perk = { slots = 2 } },
			{ id = 3, name = "Mega Slots", perk = { slots = 4 } },
		},
	},
}
