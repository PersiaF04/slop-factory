-- Sample game spec for the collector template ("Goofball Heist", an original theme with
-- characters made for this project). The factory CLI generates this from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

local config = {
	style = "classic", -- or "anime" (#208): fonts and outlines from the style pack
	audience = "all-ages",
	name = "Goofball Heist",
	uniqueMechanic = "Grab goofballs off a shared conveyor and sneak them out of rival bases before the tag",
	saveVersion = 4,
	theme = { primary = "#ff922b", accent = "#74c0fc" },
	currencies = { "Cash" },
	cash = "Cash",
	base = { slots = 4, storage = 20 },
	belt = { every = 3, size = 5, lifetime = 20 },
	steal = { seconds = 20, range = 30, tagRange = 8 },
	lock = { seconds = 30, cooldown = 60 },
	-- Away, placed characters keep earning at half pay for up to 2 hours.
	idle = { maxOfflineSeconds = 7200, rate = 0.5 },
	-- Reasons to come back: a daily streak in Cash and +50% Cash every weekend.
	returns = { daily = { 100, 250, 500, 1000, 2000, 3500, 6000 }, weekend = 0.5 },
	-- Rebirth: spend Cash, give up every character, earn +50% Cash for good. Greedy play
	-- rebirths in about 10 minutes with no wait over 5 (tests/Collector.spec.luau).
	rebirth = {
		currency = "Cash",
		baseCost = 30000,
		growth = 1.5,
		bonusPerRebirth = 0.5,
		reset = { "Cash" },
	},
	-- Trades: at most `size` characters a side; the richer side is worth at most maxValueRatio x.
	trade = { size = 4, maxValueRatio = 4 },
	collection = {
		rarities = {
			{ name = "Common", weight = 70 },
			{ name = "Rare", weight = 25 },
			{ name = "Legendary", weight = 5 },
		},
		-- value: belt price and trade value; income: Cash per second while placed in the base.
		collectibles = {
			{ id = "toastronaut", name = "Toastronaut", rarity = "Common", value = 0, income = 1 },
			{
				id = "wobblesock",
				name = "Sir Wobblesock",
				rarity = "Common",
				value = 50,
				income = 2,
			},
			{
				id = "pickle_pharaoh",
				name = "Pickle Pharaoh",
				rarity = "Rare",
				value = 400,
				income = 9,
			},
			{ id = "bagelphant", name = "Bagelphant", rarity = "Rare", value = 900, income = 18 },
			{
				id = "moon_muffin",
				name = "Moon Muffin Supreme",
				rarity = "Legendary",
				value = 6000,
				income = 90,
			},
		},
	},
	social = {
		friendBonus = { perFriend = 0.1, maxFriends = 3 },
		invites = {
			currency = "Cash",
			inviteeReward = 100,
			inviterReward = 100,
			maxInviterRewards = 20,
		},
		stealShield = 120, -- a robbed base is shielded for 2 minutes
		visits = "everyone", -- open to visitors until the host picks friends or nobody
	},
	monetization = {
		products = { { id = 1, name = "Cash Crate", grant = { currency = "Cash", amount = 5000 } } },
		passes = {
			{ id = 2, name = "Extra Slots", perk = { slots = 4 } },
			{ id = 3, name = "Double Cash", perk = { bonus = 1 } },
		},
	},
}

-- Live ops (LiveOps.start): the daily streak pays Cash from `returns.daily`. Timed events
-- come from the LiveConfig entry (`lune run tools/liveops`); the weekend boost is local.
config.liveops = {
	streak = { currency = config.cash, rewards = config.returns.daily, resetHour = 0 },
	events = {},
}

-- Spec badges award on marked moments (#327); badgeId is a publish-time placeholder.
config.badges = {
	{
		id = "firstSteal",
		name = "Sticky Fingers",
		description = "Sneak your first item out of a base",
		badgeId = 5,
		on = "steal",
	},
}
-- Board ids map to OrderedDataStores; `stat` names a leaderstat or save field.
config.leaderboards = {
	{ id = "topRebirths", stat = "rebirths" },
}

return config
