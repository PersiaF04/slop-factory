-- Sample game spec for the grow template ("Moonpetal Patch", an original theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	template = "grow",
	name = "Moonpetal Patch",
	slug = "moonpetal-patch",
	saveVersion = 1,
	currencies = { "Coins" },
	coins = "Coins",
	plots = 6,
	slots = 6, -- planting spots on a new plot
	-- Seeds grow on real time (also while the owner is offline) into a crop worth `sellValue`.
	seeds = {
		{ id = "glowbean", name = "Glowbean", cost = 10, growSeconds = 60, sellValue = 15 },
		{ id = "dewmelon", name = "Dewmelon", cost = 120, growSeconds = 600, sellValue = 200 },
		{ id = "starroot", name = "Starroot", cost = 1500, growSeconds = 3600, sellValue = 2800 },
	},
	-- One roll per harvest, in this order; weather multiplies every chance.
	mutations = {
		{ id = "Shimmering", chance = 0.01, mult = 10 },
		{ id = "Giant", chance = 0.05, mult = 3 },
	},
	monetization = {
		products = { { id = 31, name = "Restock Now", grant = { action = "restock" } } },
		passes = {
			{ id = 32, name = "Big Garden", perk = { slots = 6 } },
			{ id = 33, name = "Quick Grow", perk = { growth = 0.5 } },
		},
	},
}
