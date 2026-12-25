-- Sample game spec for the raise template ("Raise a Puffling", an original theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

local config = {
	template = "raise",
	style = "classic", -- or "anime" (#208): fonts and outlines from the style pack
	audience = "all-ages",
	name = "Raise a Puffling",
	uniqueMechanic = "Feed, wash and play with one puffling so its care stats decide which form it evolves into",
	slug = "raise-a-puffling",
	saveVersion = 4,
	theme = { primary = "#e8590c", accent = "#74c0fc" },
	currencies = { "Coins" },
	coins = "Coins",
	creature = { id = "puffling", name = "Puffling" },
	-- Care stats run 0..`max` and lose `decay[stat]` points a minute, also while offline.
	-- Offline decay counts at most `offline.seconds` and never pulls a stat below `offline.floor`.
	care = {
		max = 100,
		decay = { hunger = 2, mood = 1.5, energy = 1 },
		offline = { seconds = 8 * 3600, floor = 20 },
	},
	-- Shop items, bought with coins: each restores `amount` of one care stat (capped at max).
	items = {
		{ id = "sunberry", name = "Sunberry", stat = "hunger", amount = 30, cost = 10 },
		{ id = "bounce_ball", name = "Bounce Ball", stat = "mood", amount = 25, cost = 15 },
		{ id = "cloud_pillow", name = "Cloud Pillow", stat = "energy", amount = 40, cost = 20 },
	},
	-- While online and every stat is at least `threshold`, it gains `perMinute` growth points.
	growth = { perMinute = 40, threshold = 50 },
	-- Growth points needed to reach each stage, in order, and the coins a minute it earns online.
	stages = {
		{ id = "baby", name = "Baby", growth = 0, coins = 2 },
		{ id = "teen", name = "Teen", growth = 100, coins = 4 },
		{ id = "adult", name = "Adult", growth = 400, coins = 8 },
	},
	-- At `growth` an adult evolves into the branch whose `stat` it was cared for most
	-- (care actions counted per stat); a tie goes to the branch listed first.
	evolutions = {
		growth = 1000,
		coins = 12,
		branches = {
			{ id = "glutton_puff", name = "Plump Puff", stat = "hunger" },
			{ id = "jolly_puff", name = "Jolly Puff", stat = "mood" },
			{ id = "storm_puff", name = "Storm Puff", stat = "energy" },
		},
	},
	-- Releasing an evolved creature (the prestige) hatches a new baby; each one released adds
	-- `bonus` to its coins and growth multiplier for good.
	lineage = { name = "Release to the Puff Sanctuary", bonus = 0.25 },
	-- Reasons to come back: a daily login streak (coins for streak day k, then the list repeats)
	-- an `overnight` share of the creature's coins for the capped time away, and a `weekend`
	-- event boost on coins and growth.
	returns = { daily = { 20, 30, 40, 60, 80, 100, 200 }, overnight = 0.1, weekend = 0.5 },
	-- Co-play: each friend in the server adds `perFriend` to coins and growth, up to `maxFriends`.
	social = { friendBonus = { perFriend = 0.15, maxFriends = 4 } },
	-- Dress-up, bought once with coins: everyone sees the worn one on the creature.
	accessories = {
		{ id = "petal_cape", name = "Petal Cape", cost = 60, color = "#f783ac" },
		{ id = "raincloud_hat", name = "Raincloud Hat", cost = 150, color = "#4dabf7" },
		{ id = "golden_ribbon", name = "Golden Ribbon", cost = 400, color = "#ffd43b" },
	},
	monetization = {
		products = { { id = 41, name = "Instant Stage-Up", grant = { action = "stageUp" } } },
		passes = {
			{ id = 42, name = "Auto Care", perk = { autoCare = 60 } },
			{ id = 43, name = "Growth Boost", perk = { growth = 2 } },
		},
	},
	-- Spec badges award on marked moments (#327); badgeId is a publish-time placeholder.
	badges = {
		{
			id = "firstEvolution",
			name = "Proud Keeper",
			description = "Evolve your puffling for the first time",
			badgeId = 5,
			on = "evolution",
		},
	},
	-- Board ids map to OrderedDataStores; `stat` names a leaderstat or save field.
	leaderboards = {
		{ id = "topGrowth", stat = "growth" },
	},
}

-- Live ops (LiveOps.start): the daily streak pays coins from `returns.daily`. Timed events
-- come from the LiveConfig entry (`lune run tools/liveops`) and add to the weekend boost.
config.liveops = {
	streak = { currency = config.coins, rewards = config.returns.daily, resetHour = 0 },
	events = {},
}

return config
