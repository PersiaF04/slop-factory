local fs = require("@lune/fs")
local Audience = require("../tools/factory/audience")
local Contrast = require("../packages/framework/src/Contrast")
local Layout = require("../packages/framework/src/device/Layout")
local Spec = require("../tools/factory/spec")
local Style = require("../packages/framework/src/Style")

return function(t)
	t.test("every named preset exists and the default is classic", function()
		for _, name in Style.NAMES do
			t.expect(Style.PRESETS[name] ~= nil, name)
		end
		t.expect(
			Style.get(nil) == Style.PRESETS.classic and Style.get("anime") == Style.PRESETS.anime
		)
		t.expect(not pcall(Style.get, "sparkly"), "unknown styles fail loudly")
	end)

	t.test("size tokens scale linearly with the unit and the viewport scale", function()
		for name, preset in Style.PRESETS do
			local u = preset.unit
			t.expect(type(u) == "number" and u > 0, `{name} has no unit`)
			for _, scale in { 0.6, 1, 1.5 } do
				t.expect(Style.space(preset, 3, scale) == u * 3 * scale, `{name} space`)
				t.expect(Style.corner(preset, scale) == u * scale, `{name} corner`)
				t.expect(Style.stroke(preset, scale) == u / 4 * scale, `{name} stroke`)
				t.expect(Style.space(preset, 2, scale) == 2 * Style.space(preset, 1, scale))
			end
			t.expect(Style.space(preset, 1) == u and Style.text(preset, "title") >= 14)
			t.expect(not pcall(Style.text, preset, "huge" :: any), "unknown levels fail")
		end
	end)

	t.test("text never drops below 14 at the smallest phone scale", function()
		local phone = Layout.scale({ X = 390, Y = 844 })
		for name, preset in Style.PRESETS do
			for level in Style.TEXT_STEPS do
				local size = Style.text(preset, level :: any, phone)
				t.expect(size >= 14 and size == math.floor(size), `{name} {level}: {size}`)
			end
			t.expect(Style.text(preset, "small", 0.6) == 14, name)
		end
		t.expect(Style.text(Style.get(), "body") == 18, "classic body matches Layout's base 18")
	end)

	t.test("every preset's colours parse and its title card is readable", function()
		for name, preset in Style.PRESETS do
			for _, aura in preset.auras do
				t.expect(Contrast.parse(aura.color) ~= nil, `{name} aura {aura.color}`)
			end
			local text = Style.titleText(preset)
			t.expect(Contrast.ratio(text, preset.titleCard.background) >= Contrast.MIN_TEXT, name)
		end
	end)

	t.test("anime adds speed lines, impact frames, glyphs and stronger auras", function()
		local anime = Style.get("anime")
		t.expect(anime.transition.kind == "speedLines" and anime.impactFrame > 0)
		t.expect(anime.accents == "glyphs" and anime.outline > Style.get().outline)
		t.expect(Style.aura(anime, 3).size > Style.aura(anime, 1).size)
		t.expect(
			Style.aura(anime, 99) == Style.aura(anime, 3)
				and Style.aura(anime, 0) == Style.aura(anime, 1)
		)
	end)

	t.test("title cards reveal only rare rolls", function()
		local anime = Style.get("anime")
		t.expect(Style.showsTitleCard(anime, 0.005) and not Style.showsTitleCard(anime, 0.2))
		t.expect(not Style.showsTitleCard(Style.get(), 0.005), "classic keeps them for 1 in 1000")
	end)

	t.test("any spec may set style; unknown styles fail naming the field", function()
		local sample = fs.readFile("games/kite-rush/spec.yaml")
		local spec, errors = Spec.parse(sample .. "\nstyle: anime\n", "simulator")
		t.expect(spec and spec.style == "anime" and #errors == 0, table.concat(errors, "\n"))
		local _, bad = Spec.parse(sample .. "\nstyle: sparkly\n", "simulator")
		t.expect(#bad == 1 and string.find(bad[1], "style", 1, true), table.concat(bad, "\n"))
	end)

	t.test("Style.VIOLENCE agrees with the factory's audience tiers", function()
		local count = 0
		for _, tier in Audience.TIERS do
			t.expect(Style.VIOLENCE[tier.id] == tier.violence, tier.id)
			count += 1
		end
		for _ in Style.VIOLENCE do
			count -= 1
		end
		t.expect(count == 0, "Style.VIOLENCE has a tier the factory lacks")
	end)

	t.test("anime is toned down for all-ages and full from teen up", function()
		local kids, teen = Style.forAudience("anime", nil), Style.forAudience("anime", "teen")
		t.expect(teen == Style.get("anime") and Style.forAudience("anime", "mature") == teen)
		t.expect(kids.impactFrame <= 0.04 and kids.titleCard.seconds <= 2)
		for _, aura in kids.auras do
			t.expect(aura.color ~= "#f03e3e", "no red auras at all-ages")
		end
		t.expect(Style.get("anime").auras[3].color == "#f03e3e", "the shared preset is not changed")
		t.expect(#kids.auras == #teen.auras and kids.font == teen.font)
		t.expect(not pcall(Style.forAudience, "anime", "toddler"))
	end)
end
