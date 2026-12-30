-- Sample game spec for the simulator template ("Kite Rush", an original theme).
-- The factory CLI (#8) generates this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	style = "classic", -- or "anime" (#208): fonts and outlines from the style pack
	audience = "all-ages",
	name = "Kite Rush",
	uniqueMechanic = "Train wind power to fly kites up three storm zones and hatch sky critters from eggs",
	saveVersion = 11,
	currencies = { "Breeze", "Gems", "Shards" },
	train = { currency = "Breeze", base = 1, cooldown = 0.2, gust = false },
	zones = {
		{ id = "meadow", name = "Meadow", cost = 0, bonus = 0 },
		{ id = "cliffs", name = "Windy Cliffs", cost = 2000, bonus = 1 },
		{ id = "peak", name = "Storm Peak", cost = 250000, bonus = 4 },
	},
	rebirth = {
		currency = "Breeze",
		baseCost = 100000,
		growth = 1.15,
		bonusPerRebirth = 0.1, -- compounds (#975): x1.1 training a rebirth
		reset = { "Breeze" },
		perks = { { at = 1, perk = "critterSlot" } },
	},
	-- The Tempest weekend event (#981), trimmed to what the rules read: `publish` for the
	-- Dev-place override, plus the window, currency and raid clock the HUD counts down.
	publish = {
		universeId = 10794713879,
		devPlaceId = 99340643718722,
		livePlaceId = 92205887522294,
	},
	event = {
		id = "patchwork-1",
		name = "Kite-World: The Iron Sovereign's Tempest",
		currency = "Static",
		starts = 1799431200, -- Fri 2027-01-08 18:00 UTC
		ends = 1799690400, -- Mon 2027-01-11 18:00 UTC
		devAlways = true,
		raid = { every = 3600, length = 180, warn = 300, shields = 3, perPlayer = 2, taps = 40 },
	},
	-- Daily challenges and weekly quests (#849): `picks` per UTC day / ISO week from the pool;
	-- a boost names what it speeds up ("breeze" train gain, "luck" hatch odds).
	quests = {
		daily = {
			picks = 3,
			pool = {
				{
					id = "train50",
					kind = "train",
					goal = 50,
					reward = { currency = "Breeze", amount = 500 },
				},
				{
					id = "earn2000",
					kind = "earn",
					goal = 2000,
					reward = { currency = "Gems", amount = 10 },
				},
				{
					id = "hatch1",
					kind = "hatch",
					goal = 1,
					reward = { currency = "Breeze", amount = 1000 },
				},
				{
					id = "play10",
					kind = "playMinutes",
					goal = 10,
					reward = { boost = "breeze", minutes = 15 },
				},
			},
		},
		weekly = {
			picks = 3,
			pool = {
				{
					id = "train2k",
					kind = "train",
					goal = 2000,
					reward = { currency = "Breeze", amount = 25000 },
				},
				{
					id = "hatch10",
					kind = "hatch",
					goal = 10,
					reward = { boost = "luck", minutes = 30 },
				},
				{
					id = "zone1",
					kind = "unlockZone",
					goal = 1,
					reward = { currency = "Gems", amount = 50 },
				},
				{
					id = "rebirth1",
					kind = "rebirth",
					goal = 1,
					reward = { currency = "Gems", amount = 100 },
				},
			},
		},
	},
	-- Enchant altar (#888): one enchant per critter, paid in `currency` (Wind Shards).
	enchant = {
		currency = "Shards",
		enchants = {
			{ id = "breeze", name = "Breeze III", cost = 10, bonus = 0.3 },
			{ id = "luck", name = "Luck II", cost = 15, bonus = 1 },
			{ id = "giant", name = "Giant Size", cost = 20 },
		},
	},
	-- Fuse machine (#888): `count` duplicates fuse into a rarer form and pay `shards` Shards.
	fuse = {
		count = 5,
		shards = 5,
		forms = {
			{ id = "golden", name = "Golden", chance = 0.8, power = 1.5 },
			{ id = "storm_charged", name = "Storm-Charged", chance = 0.2, power = 2.5 },
		},
	},
	-- Sky Journey (#852): quest kinds earn points toward a free track of nodes claimed in order.
	journey = {
		nodes = 20,
		step = 100,
		growth = 1.1,
		points = { train = 1, hatch = 10, rebirth = 100 },
		rewards = { { currency = "Gems", amount = 10 }, { boost = "breeze", minutes = 10 } },
	},
	-- Kite Workshop (#852): one part per slot crafts a kite; its bonus is the parts' sum.
	workshop = {
		dropChance = 0.1, -- a Perfect Pull's chance of a part
		parts = {
			{
				id = "patch_sail",
				name = "Patchwork Sail",
				slot = "sail",
				rarity = "Common",
				bonus = 0.05,
			},
			{
				id = "reed_frame",
				name = "Reed Frame",
				slot = "frame",
				rarity = "Common",
				bonus = 0.05,
			},
			{ id = "bow_tail", name = "Bow Tail", slot = "tail", rarity = "Common", bonus = 0.05 },
			{ id = "bell_charm", name = "Tin Bell", slot = "charm", rarity = "Rare", bonus = 0.1 },
		},
	},
	-- Sky Rings (#852): a 5-ring trail every minute for 20 s; each ring pays 20 Trains, x2 for all.
	rings = { every = 60, open = 20, count = 5, radius = 8, pay = 20, full = 2, rare = 0.05 },
	-- Tangle duels (#852): kites within 6 studs tangle; the tap nearest the centre wins 5 Trains.
	tangle = { bonus = 5, cooldown = 30, period = 1.2, reach = 6, window = 3 },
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
	egg = { name = "Breeze Egg", currency = "Breeze", cost = 500, first = 40 },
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
	-- Mini-games (#888): piñata/obby/race clocks and pays — the factory regenerates this
	-- block from spec.yaml; it lives here so the sample game typechecks the shared code.
	minigames = {
		obby = { cooldown = 600, reward = 120 },
		pinata = { every = 600, hits = 150, orbs = 10, players = 10, pot = 60, window = 60 },
		race = {
			course = 1500,
			currency = "Gems",
			every = 900,
			lanes = 3,
			lobby = 20,
			prizes = { 25, 15, 10 },
			speed = 40,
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
		{ id = "topGustStars", stat = "gustStars" },
	},
}
