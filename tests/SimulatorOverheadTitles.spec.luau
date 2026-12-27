-- Overhead titles (#888): EventTitle wins over RebirthTitle when both are stamped, a title
-- floats as "[Title]", and no title means no overhead.
local OverheadTitles = require("../templates/simulator/src/client/ui/OverheadTitles")

local function attrs(t: { [string]: any })
	return function(attr: string)
		return t[attr]
	end
end

return function(t)
	t.test("EventTitle wins over RebirthTitle; either alone shows; neither hides", function()
		t.expect(
			OverheadTitles.titleOf(
				attrs({ EventTitle = "Sky Stitcher", RebirthTitle = "Breeze Rookie" })
			) == "Sky Stitcher"
		)
		t.expect(OverheadTitles.titleOf(attrs({ RebirthTitle = "Sky God" })) == "Sky God")
		t.expect(OverheadTitles.titleOf(attrs({ EventTitle = "" })) == nil, "empty is unset")
		t.expect(OverheadTitles.titleOf(attrs({})) == nil, "no titles")
	end)

	t.test("the overhead text brackets the title and empties without one", function()
		t.expect(OverheadTitles.textOf("Breeze Rookie") == "[Breeze Rookie]")
		t.expect(OverheadTitles.textOf(nil) == "")
	end)
end
