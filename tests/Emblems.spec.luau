-- Store emblems (#1184): every emblem the Robux store page can ask for is drawn in ShopArt's
-- shape format, every piece stays inside its square on a real Theme colour, and the first
-- piece stands off its disc, so no store card ever falls back to an emoji or a blank square.
local Emblems = require("../templates/simulator/src/shared/Emblems")
local ShopArt = require("../templates/simulator/src/shared/ShopArt")
local Store = require("../templates/simulator/src/shared/Store")
local Theme = require("../templates/simulator/src/shared/Theme")
local Config = require("../games/kite-rush/Config")

return function(t)
	t.test("every store entry's emblem has a drawing", function()
		for _, e in Store.entries(Config) do
			t.expect(Emblems[e.emblem] ~= nil, `{e.name} needs the {e.emblem} emblem`)
		end
		t.expect(Emblems.warp == ShopArt.ICON.warp, "Zone Warp matches the Shop's warp icon")
	end)

	t.test("pieces are on Theme colours and inside the square", function()
		for key, emblem in Emblems do
			t.expect((Theme.base :: any)[emblem.back] ~= nil, `{key}: its disc is a Theme token`)
			t.expect(#emblem.shapes >= 2, `{key}: at least two paper scraps`)
			for i, s in emblem.shapes do
				local at = `{key} piece {i}`
				t.expect((Theme.base :: any)[s.colour] ~= nil, `{at}: colour is a Theme token`)
				t.expect(math.abs(s.rot or 0) <= 180, `{at}: rotation in degrees`)
				local rx, ry = ShopArt.reach(s)
				t.expect(s.x - rx >= 0 and s.x + rx <= 1, `{at}: inside the square across`)
				t.expect(s.y - ry >= 0 and s.y + ry <= 1, `{at}: inside the square down`)
			end
		end
	end)

	t.test("the first scrap reads against its disc", function()
		for key, emblem in Emblems do
			local back = (Theme.base :: any)[emblem.back]
			local first = (Theme.base :: any)[emblem.shapes[1].colour]
			-- 2:1 is a graphic edge (the scraps also carry an ink outline).
			t.expect(Theme.contrast(back, first) >= 2, `{key}: the first scrap stands off its disc`)
		end
	end)
end
