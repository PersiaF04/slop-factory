-- Sample game spec for the tower defence template ("Mossgate Defence", an original theme with
-- units and enemies made for this project). The factory CLI generates this from a spec.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

local config = {
	name = "Mossgate Defence",
	theme = { primary = "#2f9e44", accent = "#fab005" },
	uniqueMechanic = "Hold the mossgate by placing summoned defenders on a shared path and upgrading them between waves",
	saveVersion = 4, -- v2: summon pity meter; v3: last seen, for the overnight cache; v4: ascensions
	style = "classic", -- or "anime" (#208): fonts and outlines from the style pack
	audience = "all-ages",
	currencies = { "Coins", "Gems" },
	match = { cash = 250, lives = 20, players = 4, waves = 10 },
	-- Wave n has count + (n - 1) * countGrowth enemies; health and speed grow per wave.
	waves = { count = 6, countGrowth = 2, health = 1.18, speed = 1.03, bossEvery = 5, spacing = 1 },
	difficulties = {
		{ id = "easy", name = "Easy", health = 0.75, lives = 30, reward = 0.8 },
		{ id = "normal", name = "Normal", health = 1, lives = 20, reward = 1 },
		{ id = "hard", name = "Hard", health = 1.5, lives = 10, reward = 1.5 },
	},
	enemies = {
		{ id = "slug", name = "Grumble Slug", health = 20, speed = 4, reward = 6 },
		{ id = "beetle", name = "Rust Beetle", health = 45, speed = 3, reward = 10 },
		{
			id = "toad",
			name = "Thunder Toad",
			health = 600,
			speed = 1.5,
			reward = 120,
			boss = true,
		},
	},
	-- Units are the collection's collectibles: summoned between matches, placed during them.
	collection = {
		rarities = {
			{ name = "Common", weight = 70 },
			{ name = "Rare", weight = 25 },
			{ name = "Mythic", weight = 5 },
		},
		collectibles = {
			{
				id = "pebble_flinger",
				name = "Pebble Flinger",
				rarity = "Common",
				value = 1,
				cost = 100,
				range = 14,
				damage = 6,
				fireRate = 1.5,
				upgrades = { { cost = 80, damage = 4 }, { cost = 160, damage = 8, range = 4 } },
			},
			{
				id = "frost_fern",
				name = "Frost Fern",
				rarity = "Rare",
				value = 10,
				cost = 175,
				range = 12,
				damage = 10,
				fireRate = 1,
				upgrades = { { cost = 120, damage = 6, fireRate = 0.3 } },
			},
			{
				id = "spark_totem",
				name = "Spark Totem",
				rarity = "Mythic",
				value = 100,
				cost = 400,
				range = 18,
				damage = 40,
				fireRate = 0.5,
				upgrades = { { cost = 300, damage = 30, range = 4 } },
			},
		},
	},
	-- Between matches: summon units (Gems, a paid random item with published odds), level them
	-- with Coins earned in matches, and pick a loadout.
	-- Pity: 25 summons in a row without a Mythic make the next one a Mythic.
	summon = { currency = "Gems", cost = 50, pity = { rarity = "Mythic", after = 25 } },
	-- Ascend: a max-level unit goes back to level 1 for +25% match Coins and its damage, for good.
	levels = { currency = "Coins", cost = 100, growth = 1.2, bonus = 0.1, max = 10, ascend = 0.25 },
	loadout = { slots = 3, starter = "pebble_flinger" },
	-- A win also pays summonWin Gems (scaled by difficulty): two Normal wins buy a summon.
	rewards = { currency = "Coins", perWave = 10, win = 100, killShare = 0.75, summonWin = 25 },
	-- Reasons to come back: a daily login streak (Coins for streak day k, then the list repeats)
	-- a weekend event (+1 = double match Coins, Saturday and Sunday UTC) and an overnight
	-- supply cache (Coins per hour away, capped).
	returns = {
		daily = { 50, 75, 100, 150, 200, 250, 500 },
		weekend = 1,
		offline = { perHour = 20, capHours = 12 },
	},
	monetization = {
		products = { { id = 1, name = "Summon Pack", grant = { currency = "Gems", amount = 500 } } },
		passes = {
			{ id = 2, name = "Extra Loadout Slot", perk = { loadoutSlots = 1 } },
			{ id = 3, name = "Double Speed", perk = { matchSpeed = 2 } },
		},
	},
	map = {
		path = { { 0, 0 }, { 60, 0 }, { 60, 40 }, { 120, 40 } },
		spots = { { 30, 10 }, { 50, 20 }, { 70, 20 }, { 90, 30 }, { 100, 50 }, { 30, -10 } },
	},
	-- Spec badges award on marked moments (#327); badgeId is a publish-time placeholder.
	badges = {
		{
			id = "firstWave",
			name = "Gatekeeper",
			description = "Clear your first wave",
			badgeId = 5,
			on = "wave-clear",
		},
	},
}

-- Live ops (#337): the streak pays Coins from `returns.daily` on a ClaimStreak tap;
-- scheduled events come from the LiveConfig entry (`lune run tools/liveops`).
config.liveops = {
	streak = { currency = "Coins", rewards = config.returns.daily, resetHour = 0 },
	events = {},
}

return config
