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
	t.test("light text is never touched", function()
		local look = TextInk.decide(base.chalk, base.buy)
		t.expect(look.text == nil and look.outline == nil)
	end)
	t.test("the client mounts it over every ScreenGui", function()
		local fs = require("@lune/fs")
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(string.find(init, "require(script.TextInk).mount(", 1, true) ~= nil, "mounted")
	end)
end
