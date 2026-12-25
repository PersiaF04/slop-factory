local Moments = require("../packages/framework/src/Moments")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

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
			for _, template in { "simulator", "tycoon", "obby", "grow", "tame", "fighter" } do
				local server = fs.readFile(`templates/{template}/src/server/init.server.luau`)
				t.expect(
					string.find(server, "require(Framework.Moments).shared", 1, true),
					template
				)
				t.expect(
					string.find(server, 'moments.mark("', 1, true),
					`{template} marks no moment`
				)
			end
		end
	)
end
