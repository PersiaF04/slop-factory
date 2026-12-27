-- Critter Index detail page (#1177): the hint under the name and the turning camera's framing.
local CritterDetail = require("../templates/simulator/src/client/ui/CritterDetail")
local CritterIndex = require("../templates/simulator/src/shared/CritterIndex")

local TEXT = CritterIndex.TEXT

return function(t)
	t.test("the hint says how many you own, which egg hatches it, or that it is a gift", function()
		local zone = { egg = "Storm Egg", name = "Storm Peak", gift = false }
		local owned = CritterDetail.line(TEXT, { found = true, count = 3 }, zone)
		t.expect(owned == "Owned x3", owned)
		local hatch = CritterDetail.line(TEXT, { found = false, count = 0 }, zone)
		t.expect(hatch == "Hatch it from the Storm Egg", hatch)
		local gift = CritterDetail.line(TEXT, { found = false, count = 0 }, { gift = true })
		t.expect(gift == TEXT.gift, gift)
		local eggless = CritterDetail.line(TEXT, { found = false, count = 0 }, { name = "Far" })
		t.expect(eggless == "Hatch it from the Far", "no egg name falls back to the zone's")
	end)

	t.test("the camera stands back far enough to fit the whole model", function()
		local d = CritterDetail.distance(2, 2, 2, CritterDetail.FOV)
		local radius = math.sqrt(12) / 2
		t.expect(math.atan(radius / d) * 2 < math.rad(CritterDetail.FOV), "fits the view")
		t.expect(CritterDetail.distance(4, 4, 4, 40) > d, "bigger critters, further away")
		t.expect(CritterDetail.distance(0, 0, 0, 40) > 0, "a degenerate box still gets a camera")
	end)
end
