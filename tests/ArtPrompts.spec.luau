-- Art prompts (#756): every committed game gets a sorted list of art-kit pieces, one per anchor,
-- whose prompts never name another game, franchise, character or brand.
local fs = require("@lune/fs")
local Cli = require("../tools/factory/cli")
local IpGuard = require("../tools/factory/ipguard")
local Prompts = require("../tools/factory/art/prompts")
local Spec = require("../tools/factory/spec")

-- On top of the spec IP guard's anime list: games, studios and brands art prompts must not borrow.
local FRANCHISES = "Minecraft, Fortnite, Roblox, Mario, Zelda, Kirby, Nintendo, Disney, Pixar, "
	.. "Ghibli, Lego, Sanrio, Hello Kitty, Adopt Me, Pet Simulator, Bee Swarm, Blox Fruits, "
	.. "Grow a Garden, Brookhaven, Jailbreak, Star Wars, Harry Potter, Warhammer"
local BLOCKLIST = IpGuard.parse(fs.readFile("tools/factory/ip-blocklist.txt") .. "\n" .. FRANCHISES)

local function games(): { { slug: string, template: string, spec: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local path = `games/{slug}/spec.yaml`
		if fs.isFile(path) then
			local text = fs.readFile(path)
			local template = string.match(text, "\ntemplate:%s*([%w_]+)") :: string
			table.insert(
				found,
				{ slug = slug, template = template, spec = Spec.parse(text, template) }
			)
		end
	end
	return found
end

return function(t)
	t.test("the default lists a spawn, each zone and each collectible and enemy", function()
		local spec = {
			name = "Test Isle",
			slug = "test-isle",
			theme = { primary = "#123456", accent = "#abcdef" },
			zones = { { id = "a", name = "Dune" }, { id = "b", name = "Reef" } },
			collection = { collectibles = { { id = "moth", name = "Dusk Moth" } } },
			enemies = { { id = "crab", name = "Rock Crab" } },
		}
		local doc = Prompts.build("nope", spec)
		local anchors = {}
		for _, piece in doc.pieces do
			table.insert(anchors, `{piece.anchor} {piece.tool}`)
		end
		t.expect(doc.game == "test-isle" and doc.template == "nope")
		t.expect(
			table.concat(anchors, ",")
				== "Collectible:moth mesh,Enemy:crab mesh,Spawn procedural,Zone:1 scene,Zone:2 scene"
		)
		local reef = doc.pieces[5].prompt
		t.expect(string.find(reef, "Reef area of Test Isle, area 2 of 2", 1, true) ~= nil, reef)
		t.expect(string.find(reef, "#123456", 1, true) and string.find(reef, "#abcdef", 1, true))
	end)

	t.test("collectibles that are not creatures get a neutral prompt", function()
		local text = fs.readFile("games/sash-spirit-rng/spec.yaml")
		local doc = Prompts.build("rng", Spec.parse(text, "rng"))
		local found = 0
		for _, piece in doc.pieces do
			if piece.anchor == "Collectible:rope_belt" then
				found += 1
				t.expect(
					string.find(piece.prompt, "A collectible called Rope Belt", 1, true) ~= nil
				)
				t.expect(string.find(piece.prompt, "creature", 1, true) == nil, piece.prompt)
			end
		end
		t.expect(found == 1, "Rope Belt is listed once")
	end)

	t.test("the franchise blocklist catches a borrowed name", function()
		local spec =
			{ name = "X", collection = { collectibles = { { id = "p", name = "Pikachu" } } } }
		t.expect(#IpGuard.check(Prompts.build("nope", spec).pieces, BLOCKLIST) > 0)
		spec.collection.collectibles[1].name = "Minecraft Pig"
		t.expect(#IpGuard.check(Prompts.build("nope", spec).pieces, BLOCKLIST) > 0)
	end)

	t.test("art <slug> asks for prompts; art <template> <spec> still uploads", function()
		local cmd = Cli.parse({ "art", "kite-rush" })
		t.expect(cmd ~= nil and cmd.prompts == true and cmd.spec == "kite-rush")
		local upload = Cli.parse({ "art", "simulator", "games/kite-rush/spec.yaml" })
		t.expect(upload ~= nil and not upload.prompts and Cli.parse({ "art", "Kite Rush" }) == nil)
	end)

	t.test("kite-rush has its art.prompts.json committed", function()
		t.expect(fs.isFile("games/kite-rush/art.prompts.json"))
	end)

	for _, entry in games() do
		t.test(`{entry.slug}: art prompts are original, unique per anchor and stable`, function()
			t.expect(entry.spec ~= nil, "spec parses")
			local doc = Prompts.build(entry.template, entry.spec)
			t.expect(#doc.pieces > 0, "at least one piece")
			local seen = {}
			for _, piece in doc.pieces do
				t.expect(not seen[piece.anchor], `{piece.anchor} is listed twice`)
				seen[piece.anchor] = true
			end
			local blocked = IpGuard.check(doc.pieces, BLOCKLIST)
			t.expect(#blocked == 0, table.concat(blocked, "\n"))
			t.expect(Prompts.json(doc) == Prompts.json(Prompts.build(entry.template, entry.spec)))
			-- Golden, like Config.luau: a committed list must equal a fresh one.
			local path = `games/{entry.slug}/art.prompts.json`
			t.expect(
				not fs.isFile(path) or fs.readFile(path) == Prompts.json(doc),
				`{path} is stale: run 'lune run tools/factory art {entry.slug}'`
			)
		end)
	end
end
