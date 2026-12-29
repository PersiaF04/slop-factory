-- AtlasEpisodes (#1756 E1): Kite Rush's six hand-tuned episodes lay over the generator, keep
-- the sawtooth, and the factory rejects a table that breaks it.
local Atlas = require("../templates/simulator/src/shared/Atlas")
local AtlasEpisodes = require("../templates/simulator/src/shared/AtlasEpisodes")
local Config = require("../games/kite-rush/Config")
local Spec = require("../tools/factory/spec")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

return function(t)
	local atlas = AtlasEpisodes.new(Config.atlas)

	t.test("hand-tuned levels take the table's type and difficulty, the goal follows", function()
		local ep = Config.atlas.episodes[2]
		local l = atlas.level(15 + 4)
		t.expect(l.type == ep.types[4] and l.difficulty == ep.difficulty[4], l.type)
		t.expect(l.goal.text == Atlas.goal(l.type, l.difficulty).text, l.goal.text)
		t.expect(l.seed == Atlas.level(19, Config.atlas.seed).seed, "the course seed is kept")
		t.expect(atlas.level(15).type == "defence" and atlas.level(15).kind == "boss", "boss")
	end)

	t.test("past the table the generator runs on, and Atlas maths still reach through", function()
		for n = 91, 120 do
			local a, b = atlas.level(n), Atlas.level(n, Config.atlas.seed)
			t.expect(a.type == b.type and a.difficulty == b.difficulty, `{n}`)
		end
		t.expect(atlas.stars == Atlas.stars and atlas.reward == Atlas.reward, "shared maths")
		t.expect(AtlasEpisodes.new(nil).level(5).type == Atlas.level(5, 1).type, "no spec")
	end)

	t.test("Kite Rush's six episodes validate; validate names every broken rule", function()
		t.expect(#Config.atlas.episodes == 6, "episodes 1-6 are hand-tuned")
		t.expect(#AtlasEpisodes.validate(Config.atlas, Config.zones) == 0, "as shipped")
		local bad = serde.decode("json", serde.encode("json", Config.atlas))
		local e1 = bad.episodes[1]
		e1.zone = "nowhere"
		e1.types[15], e1.types[3] = "rings", e1.types[2]
		e1.difficulty[10] = e1.difficulty[9]
		bad.episodes[2].difficulty[1] = 99
		table.remove(bad.episodes[3].types)
		local errors = table.concat(AtlasEpisodes.validate(bad, Config.zones), "; ")
		for _, want in
			{
				"episodes[1].zone",
				"types[15]: level 15 is the defence boss",
				"types[3]: dive twice in a row",
				"storm spike",
				"starts below the last one's boss",
				"episodes[3].types and difficulty: need 15",
			}
		do
			t.expect(string.find(errors, want, 1, true) ~= nil, `{want} in {errors}`)
		end
	end)

	t.test("the factory reports a broken atlas block with its path", function()
		local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
		spec.atlas.episodes[1].types[5] = "pinata"
		local errors =
			table.concat(select(2, Spec.parse(serde.encode("yaml", spec), "simulator")), "; ")
		local want = "atlas.episodes[1].types[5]: pinata is not an Atlas type"
		t.expect(string.find(errors, want, 1, true) ~= nil, errors)
	end)
end
