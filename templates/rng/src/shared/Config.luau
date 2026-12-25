-- Sample game spec for the rng template ("Wisp RNG", an original theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	template = "rng",
	name = "Wisp RNG",
	slug = "wisp-rng",
	uniqueMechanic = "Free timed rolls with a visible pity counter: 60 dry rolls guarantee an Epic or rarer wisp",
	saveVersion = 1,
	theme = { primary = "#7048e8", accent = "#63e6be" },
	style = "classic", -- or "anime" (#208): fonts, outlines and title cards for rare rolls
	audience = "all-ages",
	-- Wisps to roll for; the equipped one orbits the avatar. Odds are shown as "1 in N".
	collection = {
		rarities = {
			{ name = "Common", weight = 600 },
			{ name = "Uncommon", weight = 280 },
			{ name = "Rare", weight = 90 },
			{ name = "Epic", weight = 25 },
			{ name = "Mythic", weight = 5 },
		},
		collectibles = {
			{ id = "dust_mote", name = "Dust Mote", rarity = "Common", value = 1 },
			{ id = "dew_spark", name = "Dew Spark", rarity = "Common", value = 1 },
			{ id = "moth_glow", name = "Moth Glow", rarity = "Uncommon", value = 3 },
			{ id = "tide_lantern", name = "Tide Lantern", rarity = "Rare", value = 10 },
			{ id = "ember_crown", name = "Ember Crown", rarity = "Epic", value = 40 },
			{ id = "void_halo", name = "Void Halo", rarity = "Mythic", value = 200 },
		},
	},
	-- One roll per `seconds` per player, by hand or with the Auto Roll pass.
	roll = { seconds = 1 },
	-- The `after`-th roll in a row below `rarity` is that rarity or better.
	pity = { rarity = "Epic", after = 60 },
	-- Active potions add `potion.bonus` luck each; luck passes multiply; never above `max`.
	luck = { max = 6, potion = { bonus = 1, seconds = 300 } },
	-- Return hook: free Luck Potions on the first visit of each streak day (day 7 is the big
	-- one); missing a day starts again at day 1, and potions never cost the streak anything.
	returns = { daily = { 1, 1, 2, 2, 3, 3, 5 } },
	-- Live config events (`lune run tools/liveops`); their boost raises luck, capped at max.
	liveops = { events = {} },
	monetization = {
		products = { { id = 41, name = "Luck Potion", grant = { action = "potion" } } },
		passes = {
			{ id = 42, name = "Auto Roll", perk = { autoRoll = true } },
			{ id = 43, name = "Lucky Charm", perk = { luck = 2 } },
		},
	},
	-- Spec badges award on marked moments (#327); badgeId is a publish-time placeholder.
	badges = {
		{
			id = "firstRare",
			name = "Lucky Sash",
			description = "Roll your first rare sash",
			badgeId = 5,
			on = "rare-pull",
		},
	},
}
