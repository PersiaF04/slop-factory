-- Sample game spec for the obby template ("Lantern Climb", an original theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	template = "obby",
	style = "classic", -- or "anime" (#208): fonts and outlines from the style pack
	audience = "all-ages",
	name = "Lantern Climb",
	uniqueMechanic = "Climb a tower of lantern stages where every checkpoint relights the path below",
	slug = "lantern-climb",
	saveVersion = 5,
	theme = { primary = "#845ef7", accent = "#ffa94d" },
	-- One module per stage, in order; see Rules.MODULES.
	stages = {
		"steps",
		"gap",
		"beam",
		"lava",
		"steps",
		"zigzag",
		"spinner",
		"gap",
		"beam",
		"lava",
		"zigzag",
		"spinner",
	},
	-- Trails unlock at checkpoints (Rules.trailAt): the first early, the last at the finish.
	trails = {
		{ id = "ember", name = "Ember Trail", stage = 3, color = "#ff922b" },
		{ id = "moth", name = "Moth Dust Trail", stage = 6, color = "#ffe066" },
		{ id = "aurora", name = "Aurora Trail", stage = 9, color = "#63e6be" },
		{ id = "lantern", name = "Top Lantern Trail", stage = 13, color = "#ffd43b" },
	},
	-- Reasons to come back: free skip tokens for each login streak day (day 7 pays double), a
	-- trail only weekend laps earn, and a free skip after a night away.
	returns = {
		daily = { 1, 1, 1, 1, 1, 1, 2 },
		weekend = { id = "moonlit", name = "Moonlit Weekend Trail", color = "#9775fa" },
		overnightHours = 8,
	},
	-- Live config events (`lune run tools/liveops`); the streak itself pays `returns.daily`.
	liveops = { events = {} },
	monetization = {
		products = { { id = 11, name = "Skip Stage", grant = { action = "skipStage" } } },
		passes = {
			{ id = 12, name = "Swift Shoes", perk = { walkSpeed = 24 } },
			{ id = 13, name = "Spring Boots", perk = { jumpPower = 65 } },
		},
	},
	-- Spec badges award on marked moments (#324); badgeId is a publish-time placeholder.
	badges = {
		{
			id = "firstGlow",
			name = "Lamplighter",
			description = "Relight your first checkpoint",
			badgeId = 14,
			on = "milestone",
		},
	},
	-- Board ids map to OrderedDataStores; `stat` names a leaderstat or save field.
	leaderboards = {
		{ id = "topStages", stat = "best" },
	},
}
