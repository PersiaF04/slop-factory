-- TextInk (Persia, 12-27): dark label text keeps its ink only on a light card, with no dark
-- outline there; anywhere else it turns white with a thin ink outline (the Claim look).
local TextInk = require("../templates/simulator/src/shared/TextInk")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	local ink, base = Theme.base.ink, Theme.base
	t.test("ink on a light card stays, and loses its dark outline", function()
		local look = TextInk.decide(ink, base.paper)
		t.expect(look.text == nil and look.outline == 0, "no blob on white")
	end)
	t.test("ink on every coloured fill turns white with the thin outline", function()
		for _, fill in
			{
				base.buy,
				base.accent,
				base.close,
				base.kraft,
				base.skyDeep,
				base.sky,
				base.premium,
				ink,
			}
		do
			local look = TextInk.decide(ink, fill)
			t.expect(look.text == base.chalk and look.outline == TextInk.OUTLINE, fill)
			-- The outline is what reads on the fill: ink against it at >= 3:1, or white does.
			t.expect(
				math.max(Theme.contrast(ink, fill), Theme.contrast(base.chalk, fill)) >= 3,
				`{fill} reads`
			)
		end
		local overWorld = TextInk.decide(ink, nil)
		t.expect(overWorld.text == base.chalk, "over an image or the world")
	end)
	t.test("small white text takes a thinner outline", function()
		t.expect(TextInk.outlineFor(14) == 1 and TextInk.outlineFor(24) == TextInk.OUTLINE)
	end)
	t.test("white text on a coloured fill is Medium with the thin outline (#1562)", function()
		for _, fill in { base.buy, base.accent, base.close, base.kraft, base.skyDeep, base.premium } do
			local look = TextInk.decide(base.chalk, fill, 24)
			t.expect(look.text == nil and look.outline == TextInk.OUTLINE, fill)
			t.expect(look.weight == "Medium", `{fill} Medium`)
			-- 4.5:1 for the letters: the white fill or its ink edge against the fill.
			t.expect(
				math.max(Theme.contrast(ink, fill), Theme.contrast(base.chalk, fill))
					>= Theme.TEXT_CONTRAST,
				`{fill} 4.5:1`
			)
		end
		t.expect(TextInk.decide(ink, base.buy, 24).weight == "Medium", "dark text too")
	end)
	t.test("phone floor: under 14 px stays Bold with a 1 px stroke", function()
		local look = TextInk.decide(base.chalk, base.buy, 12)
		t.expect(look.weight == "Bold" and look.outline == 1)
		t.expect(TextInk.weightFor(14) == "Medium" and TextInk.weightFor(13) == "Bold")
	end)
	t.test("light text over the world or a light card is never touched", function()
		local world, card =
			TextInk.decide(base.chalk, nil, 24), TextInk.decide(base.chalk, base.paper, 24)
		t.expect(world.outline == nil and world.weight == nil, "over the world")
		t.expect(card.outline == nil and card.weight == nil, "on a light card")
	end)
	t.test("the client applies the weight and skips the spin wheel (#2185)", function()
		local fs = require("@lune/fs")
		local src = fs.readFile("templates/simulator/src/client/TextInk.luau")
		t.expect(string.find(src, 'FindFirstAncestor("Roulette")', 1, true) ~= nil, "wheel skipped")
		t.expect(string.find(src, "label.FontFace = Font.new(", 1, true) ~= nil, "weight applied")
	end)
	t.test("the client mounts it over every ScreenGui", function()
		local fs = require("@lune/fs")
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(string.find(init, "require(script.TextInk).mount(", 1, true) ~= nil, "mounted")
	end)
end
