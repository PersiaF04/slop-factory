-- Sample game spec for the simulator template ("Kite Rush", an original theme).
-- The factory CLI (#8) generates this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	style = "classic", -- or "anime" (#208): fonts and outlines from the style pack
	audience = "all-ages",
	name = "Kite Rush",
	uniqueMechanic = "Train wind power to fly kites up three storm zones and hatch sky critters from eggs",
	saveVersion = 4,
	currencies = { "Breeze", "Gems" },
	train = { currency = "Breeze", base = 1, cooldown = 0.2, gust = false },
	zones = {
		{ id = "meadow", name = "Meadow", cost = 0, bonus = 0 },
		{ id = "cliffs", name = "Windy Cliffs", cost = 5000, bonus = 1 },
		{ id = "peak", name = "Storm Peak", cost = 250000, bonus = 4 },
	},
	rebirth = {
		currency = "Breeze",
		baseCost = 100000,
		growth = 1.15,
		bonusPerRebirth = 0.5,
		reset = { "Breeze" },
	},
	collection = {
		rarities = {
			{ name = "Common", weight = 75 },
			{ name = "Rare", weight = 22 },
			{ name = "Legendary", weight = 3 },
		},
		collectibles = {
			{ id = "puff_sprite", name = "Puff Sprite", rarity = "Common", value = 1, bonus = 0.1 },
			{
				id = "leaf_glider",
				name = "Leaf Glider",
				rarity = "Common",
				value = 2,
				bonus = 0.15,
			},
			{ id = "gale_moth", name = "Gale Moth", rarity = "Rare", value = 10, bonus = 0.5 },
			{
				id = "thunder_ray",
				name = "Thunder Ray",
				rarity = "Legendary",
				value = 100,
				bonus = 2,
			},
		},
	},
	egg = { name = "Breeze Egg", currency = "Breeze", cost = 500 },
	-- Framework LiveOps (#335) pays the daily streak in egg-sized steps (day 1 is a free egg).
	liveops = {
		streak = {
			currency = "Breeze",
			rewards = { 500, 500, 1000, 1000, 1500, 1500, 2500 },
			resetHour = 0,
		},
		events = {},
	},
	upgrade = { name = "Bigger Kite", cost = 25, growth = 1.2, bonus = 0.2 },
	inventory = { capacity = 50, slots = 3 },
	social = {
		friendBonus = { perFriend = 0.1, maxFriends = 3 },
		invites = {
			currency = "Gems",
			inviteeReward = 25,
			inviterReward = 25,
			maxInviterRewards = 20,
		},
	},
	monetization = {
		products = { { id = 1, name = "Gem Pack", grant = { currency = "Gems", amount = 100 } } },
		passes = {
			{ id = 2, name = "Double Breeze", perk = { bonus = 1 } },
			{ id = 3, name = "Auto Train", perk = { autoTrain = true } },
			{ id = 4, name = "Lucky Kite", perk = { luck = 1 } },
		},
	},
	-- Spec badges award on marked moments (#324); badgeId is a publish-time placeholder.
	badges = {
		{
			id = "firstHatch",
			name = "Egg Cracker",
			description = "Hatch your first kite",
			badgeId = 5,
			on = "hatch",
		},
	},
	-- Board ids map to OrderedDataStores; `stat` names a leaderstat or save field.
	leaderboards = {
		{ id = "topRebirths", stat = "rebirths" },
	},
}
