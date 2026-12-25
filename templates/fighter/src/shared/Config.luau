-- Sample game spec for the fighter template ("Toast Aura Dojo", an original anime-style theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.

local config = {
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
		{ id = "whisk_whirl", name = "Whisk Whirl", stat = "speed", requires = 150, damage = 30 },
		{ id = "steam_halo", name = "Steam Halo", stat = "spirit", requires = 220, damage = 40 },
		{ id = "butter_burst", name = "Butter Burst", stat = "power", requires = 290, damage = 55 },
		{ id = "sizzle_comet", name = "Sizzle Comet", stat = "power", requires = 400, damage = 75 },
	},
	-- Avatar transformation tiers (#208 part 8): a `charge`-second charge-up, then the tier's
	-- multiplier on training and damage for `seconds`, then `cooldown` seconds before the next.
	-- Each unlocks once: at a stats `total`, or on reaching a rank or clearing a raid boss.
	transformation = {
		name = "Breakfast Ascension",
		charge = 2,
		tiers = {
			{
				id = "toast_glow",
				name = "Toast Glow",
				multiplier = 2,
				seconds = 30,
				cooldown = 120,
				aura = "ember",
				palette = { aura = "#ff922b", hair = "#e8590c", eyes = "#fff3bf" },
				unlock = { total = 2000 },
			},
			{
				id = "syrup_storm",
				name = "Syrup Storm",
				multiplier = 2.5,
				seconds = 30,
				cooldown = 150,
				aura = "storm",
				palette = { aura = "#69db7c", hair = "#2b8a3e", eyes = "#d8f5a2" },
				unlock = { total = 2000, milestone = "kettle_titan" },
			},
			{
				id = "breakfast_ascension",
				name = "Breakfast Ascension",
				multiplier = 3.5,
				seconds = 25,
				cooldown = 180,
				aura = "halo",
				palette = { aura = "#845ef7", hair = "#e599f7", eyes = "#f3d9fa" },
				unlock = { total = 8000, milestone = "storm_waffle" },
			},
		},
	},
	-- Dojo gear, bought in order with raid coins: each piece adds `gain` to the training
	-- multiplier, so coins always have a next thing to buy. Onboarding's guarantee pays the first.
	gear = {
		{ id = "toast_tongs", name = "Toast Tongs", cost = 20, gain = 0.1 },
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
	-- Ascension: at `total * (1 + growth * ascensions)` stats, reset them for +`bonus` training.
	ascension = { name = "Fresh Batch", total = 2000, growth = 0.6, bonus = 0.5 },
	-- PvP duels: both start at `health` and hit at base technique damage (nothing paid applies);
	-- a win pays `reward` coins for the first `dailyWins` wins a day.
	duel = { health = 150, reward = 40, dailyWins = 5, inviteSeconds = 30 },
	-- Return hooks: streak coins on the first visit of each day (day 7 is the big one), coins
	-- for each hour away while the fighter meditates (up to `maxHours`) and a timed event.
	returns = {
		daily = { 20, 30, 40, 60, 80, 100, 300 },
		offline = { perHour = 25, maxHours = 12 },
		-- Timed event: every `every` hours (UTC) for `lasts` minutes, training x(1 + boost).
		event = { name = "Griddle Rush", every = 3, lasts = 20, boost = 1 },
	},
	-- Product and pass ids are placeholders until the game's products exist on Roblox.
	-- Instant Transform skips the total and the cooldown; Training Boost multiplies training.
	monetization = {
		products = { { id = 51, name = "Instant Transform", grant = { action = "transform" } } },
		passes = { { id = 52, name = "Training Boost", perk = { train = 2 } } },
	},
	-- Spec badges award on marked moments (#327); badgeId is a publish-time placeholder.
	badges = {
		{
			id = "firstWhistle",
			name = "First Whistle",
			description = "Reach your first training milestone",
			badgeId = 5,
			on = "milestone",
		},
	},
}

-- Live ops (#337): the streak pays Coins from `returns.daily` on a ClaimStreak tap;
-- scheduled events come from the LiveConfig entry (`lune run tools/liveops`).
config.liveops = {
	streak = { currency = config.coins, rewards = config.returns.daily, resetHour = 0 },
	events = {},
}

return config
