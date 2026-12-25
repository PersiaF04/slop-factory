local Config = require("../templates/collector/src/shared/Config")
local Kit = require("../templates/collector/src/shared/Kit")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/collector/src/shared/Rules")

return function(t)
	t.test("the collector kit lays out base pads and scenery that keeps bases clear", function()
		local layout = Kit.layout(Config, MapKit, 6)
		t.expect(#layout.pads == 6 and layout.pads[2].x == 70 and layout.pads[2].z == 60)
		t.expect(#layout.props > 12, `props {#layout.props}`)
		for _, prop in layout.props do
			for plot = 1, 6 do
				local x, z = Rules.baseCenter(plot)
				local inside = math.abs(prop.x - x) <= Kit.PAD[1] / 2
					and math.abs(prop.z - z) <= Kit.PAD[2] / 2
				t.expect(not inside, `prop on base {plot}`)
				t.expect(
					not (math.abs(prop.x - x) <= 30 and math.abs(prop.z - 30) < 10),
					"walkway clear"
				)
			end
		end
	end)

	t.test("each collector game gets its own stable scenery", function()
		local a, again = Kit.layout(Config, MapKit, 4), Kit.layout(Config, MapKit, 4)
		local other = table.clone(Config)
		other.slug = "another-heist"
		t.expect(
			a.props[2].x == again.props[2].x
				and Kit.layout(other, MapKit, 4).props[1].x ~= a.props[1].x
		)
	end)
end
