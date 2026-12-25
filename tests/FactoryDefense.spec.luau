local serde = require("@lune/serde")
local DefenseConfig = require("../templates/defense/src/shared/Config")
local SamplePromo = require("./SamplePromo")
local Spec = require("../tools/factory/spec")

-- Parses the defence template's sample config as a spec, with `path` set to `value`.
local function parse(path: { any }, value: any)
	local spec = SamplePromo.with(DefenseConfig)
	spec.template, spec.slug = "defense", "mossgate-defence"
	spec.theme = { primary = "#2f9e44", accent = "#fab005" }
	local parent = spec
	for index = 1, #path - 1 do
		parent = parent[path[index]]
	end
	if #path > 0 then
		parent[path[#path]] = value
	end
	local parsed, errors = Spec.parse(serde.encode("yaml", spec), "defense")
	return parsed, table.concat(errors, "\n")
end

return function(t)
	t.test("defence specs: the template sample is valid, bad fields are named", function()
		local spec, errors = parse({})
		t.expect(spec ~= nil and #spec.map.spots == 6, errors)
		for _, case in
			{
				{ { "summon", "currency" }, "Gold", "summon.currency: unknown currency Gold" },
				{
					{ "summon", "pity", "rarity" },
					"Epic",
					"summon.pity.rarity: unknown rarity Epic",
				},
				{ { "loadout", "starter" }, "ghost", "loadout.starter: unknown unit ghost" },
				{
					{ "collection", "collectibles", 2, "range" },
					0,
					"frost_fern.range must be a positive",
				},
				{ { "collection", "collectibles", 3, "rarity" }, "Epic", "collection: " },
				{
					{ "enemies" },
					{
						{
							id = "toad",
							name = "Thunder Toad",
							health = 9,
							speed = 1,
							reward = 0,
							boss = true,
						},
					},
					"enemies: needs at least one enemy",
				},
				{ { "match", "players" }, 8, "match.players: must be <= 4" },
				{ { "waves", "health" }, 3, "waves.health: must be <= 2" },
				{ { "map", "path" }, { { 0, 0 } }, "map.path: needs at least 2 items" },
				{ { "difficulties", 1, "health" }, 0, "difficulties[1].health: must be > 0" },
			}
		do
			local _, found = parse(case[1], case[2])
			t.expect(string.find(found, case[3], 1, true), `{case[3]} -> {found}`)
		end
	end)
end
