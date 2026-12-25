-- Sample game spec for the fighter template ("Toast Aura Dojo", an original anime-style theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.

return {
	template = "fighter",
	name = "Toast Aura Dojo",
	uniqueMechanic = "Train three breakfast-powered stats whose balance decides which original techniques you unlock",
	slug = "toast-aura-dojo",
	saveVersion = 1,
	style = "anime",
	audience = "all-ages",
	theme = { primary = "#f08c00", accent = "#1c1c80" },
	currencies = { "Coins" },
	coins = "Coins",
	-- Each train intent adds `gain` (times the server's multipliers) to one stat, at most once
	-- per `cooldown` seconds.
	stats = { "power", "speed", "spirit" },
	train = { gain = 1, cooldown = 0.4 },
	-- Ranks E to S by total stats, with our own tier names.
	ranks = {
		{ id = "E", name = "Pebble", total = 0 },
		{ id = "D", name = "Puddle", total = 100 },
		{ id = "C", name = "Kettle", total = 500 },
		{ id = "B", name = "Thunderbun", total = 2000 },
		{ id = "A", name = "Comet", total = 8000 },
		{ id = "S", name = "Sunburst", total = 30000 },
	},
	-- A technique unlocks once its stat reaches `requires`.
	techniques = {
		{ id = "crash_spoon", name = "Crash Spoon", stat = "power", requires = 25, damage = 10 },
		{ id = "drift_teacup", name = "Drift Teacup", stat = "speed", requires = 25, damage = 8 },
		{
			id = "lantern_heart",
			name = "Lantern Heart",
			stat = "spirit",
			requires = 60,
			damage = 20,
		},
		{ id = "sizzle_comet", name = "Sizzle Comet", stat = "power", requires = 400, damage = 75 },
	},
	-- At `total` stats a fighter may transform for `seconds`: training and damage times
	-- `multiplier`, then `cooldown` seconds before the next one.
	transformation = {
		name = "Breakfast Ascension",
		total = 2000,
		multiplier = 2,
		seconds = 30,
		cooldown = 120,
	},
	-- Dojo gear, bought in order with raid coins: each piece adds `gain` to the training
	-- multiplier, so coins always have a next thing to buy.
	gear = {
		{ id = "wooden_spatula", name = "Wooden Spatula", cost = 50, gain = 0.5 },
		{ id = "oven_mitts", name = "Oven Mitts", cost = 150, gain = 0.5 },
		{ id = "iron_skillet", name = "Iron Skillet", cost = 400, gain = 1 },
		{ id = "golden_whisk", name = "Golden Whisk", cost = 1000, gain = 1 },
		{ id = "thunder_toaster", name = "Thunder Toaster", cost = 2500, gain = 2 },
		{ id = "sunrise_griddle", name = "Sunrise Griddle", cost = 6000, gain = 3 },
	},
	-- PvE raid bosses: every fighter who dealt damage gets `reward` coins once when it falls.
	-- Hits are server-paced by `attack.cooldown`; damage is the technique's times the multiplier.
	attack = { cooldown = 0.5 },
	raids = {
		{ id = "kettle_titan", name = "Kettle Titan", health = 2500, reward = 150 },
		{ id = "storm_waffle", name = "Storm Waffle", health = 20000, reward = 900 },
	},
	-- Return hooks: streak coins on the first visit of each day (day 7 is the big one), and
	-- coins for each hour away while the fighter meditates, up to `maxHours`.
	returns = {
		daily = { 20, 30, 40, 60, 80, 100, 300 },
		offline = { perHour = 25, maxHours = 12 },
	},
	-- Product and pass ids are placeholders until the game's products exist on Roblox.
	-- Instant Transform skips the total and the cooldown; Training Boost multiplies training.
	monetization = {
		products = { { id = 51, name = "Instant Transform", grant = { action = "transform" } } },
		passes = { { id = 52, name = "Training Boost", perk = { train = 2 } } },
	},
}
