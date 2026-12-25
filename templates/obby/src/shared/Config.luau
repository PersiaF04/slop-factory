-- Sample game spec for the obby template ("Lantern Climb", an original theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	template = "obby",
	name = "Lantern Climb",
	uniqueMechanic = "Climb a tower of lantern stages where every checkpoint relights the path below",
	slug = "lantern-climb",
	saveVersion = 2,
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
	monetization = {
		products = { { id = 11, name = "Skip Stage", grant = { action = "skipStage" } } },
		passes = {
			{ id = 12, name = "Swift Shoes", perk = { walkSpeed = 24 } },
			{ id = 13, name = "Spring Boots", perk = { jumpPower = 65 } },
		},
	},
}
