local fs = require("@lune/fs")
local Spec = require("../tools/factory/spec")

-- Kite Rush's own world line (its arcade spot) comes out so each case supplies the world.
local SAMPLE = string.gsub(fs.readFile("games/kite-rush/spec.yaml"), "\nworld: [^\n]*", "")

local function parse(extra: string)
	local spec, errors = Spec.parse(SAMPLE .. extra, "simulator")
	return spec, table.concat(errors, "\n")
end

return function(t)
	t.test("a spec may name a whole-map Model and generated pet models", function()
		local spec, errors =
			parse("world:\n  map: 1234567\nart:\n  pets:\n    puff_sprite: 7654321\n")
		t.expect(spec ~= nil, errors)
		t.expect(spec.world.map == 1234567 and spec.art.pets.puff_sprite == 7654321, "kept")
	end)

	-- Since #970 world.map is optional: a game with a hand-built map in games/<slug>/map
	-- names only where its side-game area stands.
	t.test("a spec may place the side-game area beside a hand-built map", function()
		local spec, errors = parse("world:\n  arcade: { x: 500, y: 100, z: -20 }\n")
		t.expect(spec ~= nil, errors)
		t.expect(spec.world.arcade.x == 500 and spec.world.arcade.z == -20, "kept")
	end)

	t.test("world.map and art.pets need real Model asset ids", function()
		for _, case in
			{
				{ "world:\n  map: 99\n", "world.map: must be >= 1000000" },
				{ "world:\n  map: 1234567.5\n", "world.map: expected integer" },
				{ "world:\n  arcade: { x: 1, y: 2 }\n", "world.arcade.z: is required" },
				{ "world:\n  map: 1234567\n  size: 3\n", "world.size: is not allowed" },
				{
					"art:\n  pets:\n    puff_sprite: 12\n",
					"art.pets.puff_sprite: must be a Model asset id >= 1000000",
				},
				{ "art:\n  pets:\n    ghost: 1234567\n", "art.pets.ghost: unknown collectible" },
				{
					"art:\n  pets: 1234567\n",
					"art.pets: must be a map of pet id to Model asset id",
				},
			}
		do
			local spec, errors = parse(case[1])
			t.expect(spec == nil and string.find(errors, case[2], 1, true) ~= nil, errors)
		end
	end)
end
