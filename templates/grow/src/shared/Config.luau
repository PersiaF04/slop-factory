-- Sample game spec for the grow template ("Moonpetal Patch", an original theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	template = "grow",
	style = "classic", -- or "anime" (#208): fonts and outlines from the style pack
	audience = "all-ages",
	name = "Moonpetal Patch",
	uniqueMechanic = "Grow moonpetal seeds on real time while weather events roll rare mutations",
	slug = "moonpetal-patch",
	saveVersion = 3,
	theme = { primary = "#5f3dc4", accent = "#63e6be" },
	currencies = { "Coins" },
	coins = "Coins",
	plots = 6,
	slots = 6, -- planting spots on a new plot
	-- Seeds grow on real time (also while the owner is offline) into a crop worth `sellValue`.
	-- The shop holds `stock` of each and refills every `restockSeconds`.
	seeds = {
		{
			id = "glowbean",
			name = "Glowbean",
			cost = 10,
			growSeconds = 25,
			sellValue = 15,
			stock = 24,
		},
		{
			id = "sunpea",
			name = "Sunpea",
			cost = 40,
			growSeconds = 110,
			sellValue = 55,
			stock = 6,
		},
		{
			id = "dewmelon",
			name = "Dewmelon",
			cost = 120,
			growSeconds = 600,
			sellValue = 200,
			stock = 4,
		},
		{
			id = "lanternfig",
			name = "Lanternfig",
			cost = 450,
			growSeconds = 1500,
			sellValue = 850,
			stock = 2,
		},
		{
			id = "starroot",
			name = "Starroot",
			cost = 1500,
			growSeconds = 3600,
			sellValue = 2800,
			stock = 1,
		},
	},
	restockSeconds = 300,
	-- Each expansion adds `slots` beds and costs `cost` times its number (250, 500, ...).
	expansion = { cost = 250, slots = 3, max = 4 },
	-- A weather event runs for `lasts` seconds out of every `every`, cycling through `events`.
	weather = {
		every = 900,
		lasts = 180,
		events = { { id = "Moonrain", boost = 2 }, { id = "Starfall", boost = 5 } },
	},
	-- Pity: after 4 plain harvests in a row the next one is the commonest mutation.
	mutationPity = 5,
	-- One roll per harvest, in this order; weather multiplies every chance.
	mutations = {
		{ id = "Shimmering", chance = 0.01, mult = 10 },
		{ id = "Giant", chance = 0.05, mult = 3 },
	},
	-- Anyone may hop to a garden to watch it grow (visitors only look).
	social = {
		visits = "everyone",
		friendBonus = { perFriend = 0.1, maxFriends = 3 },
		invites = {
			currency = "Coins",
			inviteeReward = 100,
			inviterReward = 100,
			maxInviterRewards = 20,
		},
	},
	-- Daily login streak: escalating coins for each day in a row (day 8 starts the list again).
	daily = { rewards = { 20, 40, 60, 100, 150, 250, 500 } },
	-- Framework LiveOps (#335) pays that streak on a ClaimStreak tap; a missed day pauses it.
	liveops = {
		streak = {
			currency = "Coins",
			rewards = { 20, 40, 60, 100, 150, 250, 500 },
			resetHour = 0,
			pause = true,
		},
		events = {},
	},
	-- Crop index: harvest a seed plain and with every mutation to sell it for 50% more.
	index = { setBonus = 0.5 },
	-- Once the plot is fully expanded, each compost level (cost x level) adds 10% to every sale.
	compost = { cost = 500, bonus = 0.1 },
	monetization = {
		products = { { id = 31, name = "Restock Now", grant = { action = "restock" } } },
		passes = {
			{ id = 32, name = "Big Garden", perk = { slots = 6 } },
			{ id = 33, name = "Quick Grow", perk = { growth = 0.5 } },
		},
	},
	-- Spec badges award on marked moments (#324); badgeId is a publish-time placeholder.
	badges = {
		{
			id = "firstHarvest",
			name = "Green Thumb",
			description = "Harvest your first crop",
			badgeId = 34,
			on = "harvest",
		},
	},
	-- Board ids map to OrderedDataStores; `stat` names a leaderstat or save field.
	leaderboards = {
		{ id = "topGardens", stat = "extraSlots" },
	},
}
