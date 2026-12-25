local Config = require("../templates/defense/src/shared/Config")
local Kit = require("../templates/defense/src/shared/Kit")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/defense/src/shared/Rules")

return function(t)
	t.test("the defence kit lays out a playable map from the sample spec", function()
		local layout = Kit.layout(Config, MapKit)
		t.expect(#layout.path.tiles == 41 and #layout.spots.points == #Config.map.spots)
		t.expect(layout.ground.x == 60 and layout.ground.z == 20 and layout.ground.size == 180)
		t.expect(#layout.props == 24, `props {#layout.props}`)
		for _, prop in layout.props do
			for distance = 0, Rules.pathLength(Config.map.path), 1 do
				local x, z = Rules.pointAt(Config.map.path, distance)
				t.expect((prop.x - x) ^ 2 + (prop.z - z) ^ 2 >= 4 ^ 2, "scenery off the path")
			end
			for _, spot in Config.map.spots do
				t.expect(
					(prop.x - spot[1]) ^ 2 + (prop.z - spot[2]) ^ 2 >= 8 ^ 2,
					"build spots kept free"
				)
			end
			t.expect(math.abs(prop.x - 60) <= 90 and math.abs(prop.z - 20) <= 90, "on the ground")
		end
	end)

	t.test("each game gets its own scenery in its own colours", function()
		local a = Kit.layout(Config, MapKit)
		local other = table.clone(Config)
		other.slug, other.theme = "another-defence", { primary = "#1c7ed6", accent = "#f76707" }
		local b = Kit.layout(other, MapKit)
		t.expect(Kit.layout(Config, MapKit).props[3].x == a.props[3].x, "stable per game")
		t.expect(b.props[1].x ~= a.props[1].x and b.ground.colour[3] ~= a.ground.colour[3])
	end)
end
