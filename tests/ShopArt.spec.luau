-- ShopArt (#1176): the Shop's cut-paper icons stay inside their square, on Theme colours.
local ShopArt = require("../templates/simulator/src/shared/ShopArt")
local ShopTabs = require("../templates/simulator/src/shared/ShopTabs")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("every icon piece stays inside its square, on a Theme colour", function()
		for name, icon in ShopArt.ICON do
			t.expect(Theme.base[icon.back] ~= nil, `{name}: back {icon.back} is a token`)
			t.expect(#icon.shapes >= 3, `{name}: drawn from at least three pieces`)
			for i, shape in icon.shapes do
				local rx, ry = ShopArt.reach(shape)
				local inside = shape.x - rx >= 0
					and shape.x + rx <= 1
					and shape.y - ry >= 0
					and shape.y + ry <= 1
				t.expect(inside, `{name} piece {i} leaves the square`)
				t.expect(Theme.base[shape.colour] ~= nil, `{name} piece {i}: {shape.colour}`)
				t.expect(shape.colour ~= icon.back, `{name} piece {i} vanishes into its disc`)
			end
		end
	end)

	t.test("every card kind has a real icon, and an unknown one falls back to a boost", function()
		for kind in ShopTabs.KIND do
			if kind ~= "odds" then -- the odds table is a list, not a card
				t.expect(ShopArt.FOR[kind] ~= nil, `{kind} has an icon`)
				t.expect(ShopArt.ICON[ShopArt.FOR[kind]] ~= nil, `{kind}'s icon exists`)
			end
		end
		t.expect(ShopArt.icon("mystery") == ShopArt.ICON.boost)
	end)

	t.test("a rotated piece reaches its half-diagonal; a square one its half-size", function()
		local rx, ry = ShopArt.reach({ x = 0.5, y = 0.5, w = 0.4, h = 0.2, colour = "ink" })
		t.expect(rx == 0.2 and ry == 0.1)
		rx = ShopArt.reach({ x = 0.5, y = 0.5, w = 0.3, h = 0.4, colour = "ink", rot = 45 })
		t.expect(math.abs(rx - 0.25) < 1e-9)
	end)
end
