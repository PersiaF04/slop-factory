-- Sample game config for the collector template ("Goober Grotto", an original theme).
-- Every character is invented for this project. Fields are added as later parts need them.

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
			{ id = "pebblekin", name = "Pebblekin", rarity = "Common", value = 1 },
			{ id = "noodlefox", name = "Noodlefox", rarity = "Rare", value = 8 },
			{ id = "crumb_king", name = "Crumb King", rarity = "Mythic", value = 60 },
		},
	},
	inventory = { capacity = 40, slots = 4 },
}
