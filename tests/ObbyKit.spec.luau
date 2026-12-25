local Config = require("../templates/obby/src/shared/Config")
local Kit = require("../templates/obby/src/shared/Kit")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/obby/src/shared/Rules")

return function(t)
	t.test(
		"obby scenery floats beside the course, at stage heights, out of the jump corridor",
		function()
			local scenery = Kit.scenery(Config, MapKit)
			t.expect(#scenery.props >= #Config.stages, `props {#scenery.props}`)
			local length = #Config.stages * Rules.STAGE_LENGTH
			for _, prop in scenery.props do
				t.expect(math.abs(prop.x) >= Kit.CORRIDOR - 1, `x {prop.x} is in the corridor`)
				t.expect(prop.z >= 0 and prop.z <= length)
				local stage =
					math.clamp(math.floor(prop.z / Rules.STAGE_LENGTH) + 1, 1, #Config.stages)
				t.expect(prop.y == Rules.origin(stage)[2] - 6, "below its stage")
			end
			t.expect(scenery.colours.accent and scenery.colours.light)
		end
	)

	t.test("each obby gets its own stable scenery", function()
		local again = Kit.scenery(Config, MapKit)
		local other = table.clone(Config)
		other.slug = "another-climb"
		t.expect(again.props[1].x == Kit.scenery(Config, MapKit).props[1].x)
		t.expect(Kit.scenery(other, MapKit).props[1].x ~= again.props[1].x)
	end)
end
