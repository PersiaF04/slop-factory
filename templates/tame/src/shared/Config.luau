-- Sample game spec for the tame template ("Tame a Glimmer", an original theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	template = "tame",
	style = "classic", -- or "anime" (#208): fonts and outlines from the style pack
	audience = "all-ages",
	name = "Tame a Glimmer",
	uniqueMechanic = "Calm wild glimmers with a timing minigame, then bond with them as followers",
	slug = "tame-a-glimmer",
	saveVersion = 3,
	theme = { primary = "#4c6ef5", accent = "#ffd43b" },
	-- Wild creatures: each lives in one zone and spawns there by its rarity's weight.
	collection = {
		rarities = {
			{ name = "Common", weight = 70 },
			{ name = "Rare", weight = 25 },
			{ name = "Legendary", weight = 5 },
		},
		collectibles = {
			{
				id = "puddle_newt",
				name = "Puddle Newt",
				rarity = "Common",
				value = 1,
				zone = "pond",
			},
			{ id = "moss_hopper", name = "Moss Hopper", rarity = "Rare", value = 5, zone = "pond" },
			{ id = "ember_fox", name = "Ember Fox", rarity = "Common", value = 2, zone = "ridge" },
			{ id = "frost_owl", name = "Frost Owl", rarity = "Rare", value = 10, zone = "ridge" },
			{
				id = "star_stag",
				name = "Star Stag",
				rarity = "Legendary",
				value = 50,
				zone = "ridge",
			},
		},
	},
	-- `bond` is the roster's total bond needed to enter; `wild` is how many roam at once.
	zones = {
		{ id = "pond", name = "Glimmer Pond", bond = 0, wild = 6 },
		{ id = "ridge", name = "Ember Ridge", bond = 100, wild = 4 },
	},
	-- The taming meter sweeps 0 -> 1 -> 0 every `period` seconds; stopping it in the top
	-- `windows[rarity]` of its range tames. A failed try locks taming for `cooldown` seconds.
	taming = { period = 2, cooldown = 4, windows = { Common = 0.5, Rare = 0.25, Legendary = 0.1 } },
	-- Up to `follow` creatures follow the player; followers gain `bond.perSecond` bond.
	roster = { slots = 6, follow = 3 },
	bond = { perSecond = 1, perLevel = 50, maxLevel = 10 },
	-- Live config events (`lune run tools/liveops`); the streak pays Hooks.DAILY's lures.
	liveops = { events = {} },
	monetization = {
		products = { { id = 31, name = "Taming Lure", grant = { action = "lure" } } },
		passes = {
			{ id = 32, name = "Big Den", perk = { rosterSlots = 6 } },
			{ id = 33, name = "Quick Tamer", perk = { tameBonus = 0.5 } },
		},
	},
	-- Spec badges award on marked moments (#324); badgeId is a publish-time placeholder.
	badges = {
		{
			id = "firstTame",
			name = "Calm Hands",
			description = "Tame your first glimmer",
			badgeId = 34,
			on = "tame",
		},
	},
	-- Board ids map to OrderedDataStores; `stat` names a leaderstat or save field.
	leaderboards = {
		{ id = "topBonds", stat = "blessings" },
	},
}
