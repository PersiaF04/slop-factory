-- Kite Rush save compatibility (#852 lane H): zones 4 to 8 and their eggs and critters get new,
-- sillier names, but a save stores only ids (data.zones[id], inventory item ids, eggs by zone id).
-- A save made before the rename must still open the same zones and hold the same critters, with
-- the same rarity and egg, under the same save version.
local fs = require("@lune/fs")
local Rules = require("../templates/simulator/src/shared/Rules")
local Spec = require("../tools/factory/spec")

-- 5 through the rename; v6-v11 add new blocks only (tutorials, minigames, the Sky Atlas,
-- the generated-zone reach, race laps, zone arrivals, #1756), which KiteRushSaveSafety migrates from every save.
local SAVE_VERSION = 11
-- Every zone and critter id Kite Rush shipped with, as a save stores them: { id, rarity, zone }.
local ZONES = {
	"meadow",
	"cliffs",
	"peak",
	"canopy",
	"reef",
	"aurora",
	"forge",
	"starfall",
	"moon",
	"ringroad",
	"nebula",
	"blackhole",
	"grandma",
	"final",
}
local PETS = {
	{ "puff_sprite", "Common" },
	{ "leaf_glider", "Common" },
	{ "gale_moth", "Rare" },
	{ "thunder_ray", "Legendary" },
	{ "pebble_puffin", "Common", "cliffs" },
	{ "draft_gecko", "Common", "cliffs" },
	{ "ridge_hawklet", "Rare", "cliffs" },
	{ "squall_lynx", "Legendary", "cliffs" },
	{ "drizzle_newt", "Common", "peak" },
	{ "static_ferret", "Rare", "peak" },
	{ "cloudburst_yak", "Legendary", "peak" },
	{ "prism_beetle", "Common", "canopy" },
	{ "quartz_sloth", "Common", "canopy" },
	{ "glimmerwing_moth", "Rare", "canopy" },
	{ "geode_owl", "Legendary", "canopy" },
	{ "coral_sprat", "Common", "reef" },
	{ "dusk_seahorse", "Rare", "reef" },
	{ "ember_manta", "Legendary", "reef" },
	{ "tidebloom_whale", "Mythic", "reef" },
	{ "shimmer_hare", "Common", "aurora" },
	{ "frostwhisk_fox", "Rare", "aurora" },
	{ "veil_stag", "Legendary", "aurora" },
	{ "borealis_drake", "Mythic", "aurora" },
	{ "sparkbit", "Common", "forge" },
	{ "anvil_crab", "Rare", "forge" },
	{ "coil_hound", "Legendary", "forge" },
	{ "dynamo_golem", "Mythic", "forge" },
	{ "stardust_mouse", "Common", "starfall" },
	{ "meteor_wombat", "Rare", "starfall" },
	{ "constellation_crane", "Legendary", "starfall" },
	{ "zenith_phoenix", "Mythic", "starfall" },
	{ "crater_bunny", "Common", "moon" },
	{ "cheese_mite", "Rare", "moon" },
	{ "bounce_toad", "Legendary", "moon" },
	{ "cheese_drake", "Mythic", "moon" },
	{ "ring_snail", "Common", "ringroad" },
	{ "dust_speeder", "Rare", "ringroad" },
	{ "skate_ray", "Legendary", "ringroad" },
	{ "comet_champ", "Mythic", "ringroad" },
	{ "popcorn_sprite", "Common", "nebula" },
	{ "ding_bat", "Rare", "nebula" },
	{ "plasma_potato", "Legendary", "nebula" },
	{ "reheat_revenant", "Mythic", "nebula" },
	{ "horizon_hamster", "Common", "blackhole" },
	{ "stretch_star", "Rare", "blackhole" },
	{ "singularity_snail", "Legendary", "blackhole" },
	{ "void_cat", "Mythic", "blackhole" },
	{ "yarn_comet", "Common", "grandma" },
	{ "cookie_asteroid", "Rare", "grandma" },
	{ "knit_moth", "Legendary", "grandma" },
	{ "granny_whale", "Mythic", "grandma" },
	{ "string_sprite", "Common", "final" },
	{ "line_winder", "Rare", "final" },
	{ "cosmos_drake", "Legendary", "final" },
	{ "the_string", "Mythic", "final" },
	{ "giftwrap_gecko", "Legendary" }, -- the 30-minute playtime gift (#888), in no egg
	{ "sunday_sunkite", "Mythic" }, -- the streak day 7 gift (#888), in no egg
	{ "million_feather", "Impossible" }, -- the global one-in-a-million (#888), in every egg
}

return function(t)
	local text = fs.readFile("games/kite-rush/spec.yaml")
	local spec = Spec.parse(text, "simulator")

	t.test("kite-rush saves: the save version is the one these ids were checked at", function()
		t.expect(spec.saveVersion == SAVE_VERSION, `saveVersion {spec.saveVersion}`)
	end)

	t.test("kite-rush saves: shipped zone ids open from an old save, in order", function()
		local save = { zones = {} }
		for _, id in ZONES do
			save.zones[id] = true
		end
		t.expect(#spec.zones == #ZONES, `{#spec.zones} zones`)
		for index, id in ZONES do
			t.expect(spec.zones[index].id == id, `zone {index} is {spec.zones[index].id}, not {id}`)
			t.expect(Rules.isUnlocked(spec, save, id), `{id} opens from the old save`)
			t.expect(Rules.eggFor(spec, id).id == id, `{id} still sells its own egg`)
		end
	end)

	t.test("kite-rush saves: every shipped critter id resolves with its rarity and egg", function()
		local inventory = {}
		for index, pet in PETS do
			inventory[`uid{index}`] = { id = pet[1] }
		end
		local owned = Rules.owned(inventory)
		t.expect(#spec.collection.collectibles == #PETS, `{#spec.collection.collectibles} critters`)
		for _, pet in PETS do
			local found = Rules.pet(spec, pet[1])
			t.expect(owned[pet[1]] and found ~= nil, `{pet[1]} is still a critter`)
			t.expect(found and found.rarity == pet[2], `{pet[1]} keeps rarity {pet[2]}`)
			t.expect(found and found.zone == pet[3], `{pet[1]} stays in egg {pet[3] or "Breeze"}`)
		end
	end)
end
