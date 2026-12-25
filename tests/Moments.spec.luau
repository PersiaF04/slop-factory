local Moments = require("../packages/framework/src/Moments")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local TEMPLATES = fs.readDir("templates")
local Rng = require("../templates/rng/src/shared/Rules")
local RngConfig = require("../templates/rng/src/shared/Config")

-- A template's server and shared code, where its moment kinds are written.
local function source(template: string): string
	local text = fs.readFile(`templates/{template}/src/server/init.server.luau`)
	for _, file in fs.readDir(`templates/{template}/src/shared`) do
		text ..= fs.readFile(`templates/{template}/src/shared/{file}`)
	end
	return text
end

return function(t)
	t.test("records real moments with times from the start of the capture", function()
		local clock = 100
		local moments = Moments.new(function()
			return clock
		end)
		moments.mark("hatch") -- not recording yet: ignored
		moments.start()
		clock = 103.5
		moments.mark("hatch", "Thunder Ray")
		clock = 110
		moments.mark("rebirth")
		local timeline = moments.stop()
		moments.mark("rebirth") -- stopped: ignored
		t.expect(#timeline == 2 and timeline[1].t == 3.5 and timeline[1].detail == "Thunder Ray")
		t.expect(
			Moments.first(timeline, "rebirth") == 10 and Moments.first(timeline, "steal") == nil
		)
		t.expect(#moments.stop() == 2, "the returned timeline is a copy")
	end)

	t.test("unknown kinds are a bug even when not recording", function()
		t.expect(not pcall(Moments.new().mark, "explosion"))
	end)

	t.test("kinds match the promo brief's moment kinds", function()
		local schema = serde.decode("json", fs.readFile("tools/factory/schemas/promo.schema.json"))
		local kinds = schema.properties.moments.items.properties.kind.enum
		t.expect(table.concat(kinds, ",") == table.concat(Moments.KINDS, ","))
	end)

	t.test(
		"templates mark the shared recorder, which records nothing until a capture starts",
		function()
			t.expect(#Moments.shared.stop() == 0)
			for _, template in TEMPLATES do
				local server = fs.readFile(`templates/{template}/src/server/init.server.luau`)
				t.expect(
					string.find(server, "require(Framework.Moments).shared", 1, true),
					template
				)
				t.expect(
					-- Kinds may be computed (defense's Sim events, raise's promoMoment); the
					-- test below checks every kind a sample spec films is written in the code.
					string.find(server, "moments.mark(", 1, true),
					`{template} marks no moment`
				)
			end
		end
	)
	t.test("every template marks every moment its sample specs film", function()
		for _, slug in fs.readDir("games") do
			local path = `games/{slug}/spec.yaml`
			local spec = fs.isFile(path) and serde.decode("yaml", fs.readFile(path))
			if spec then
				local text = source(spec.template)
				for _, moment in spec.promo.moments do
					local marked = string.find(text, `"{moment.kind}"`, 1, true)
					t.expect(marked ~= nil, `{slug}: {spec.template} never marks {moment.kind}`)
				end
			end
		end
	end)

	t.test("rng marks a rare pull and every fifth new wisp in the index", function()
		local epic = { id = "e", rarity = RngConfig.pity.rarity }
		local common = { id = "c", rarity = RngConfig.collection.rarities[1].name }
		local data = { index = { a = 1, b = 1, d = 3, e = 1 } }
		t.expect(table.concat(Rng.moments(RngConfig, data, epic), ",") == "rare-pull")
		data.index.c = 1
		t.expect(table.concat(Rng.moments(RngConfig, data, common), ",") == "milestone")
		data.index.c = 2
		t.expect(#Rng.moments(RngConfig, data, common) == 0, "a repeat is no milestone")
	end)
end
