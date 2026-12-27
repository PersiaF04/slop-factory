-- device/Fit (#295 Devices bar): HUD slots laid out in the safe area at phone, tablet and
-- console sizes, flagging overflow, missing anchors and touch targets under 44.
local Fit = require("../packages/framework/src/device/Fit")

return function(t)
	t.test("a slot lays out in the phone's safe area below the notch and top bar", function()
		local area = { x = 0, y = 105, width = 390, height = 705 }
		local r = Fit.rect({ size = { 0.2, 0.1 }, pos = { 0.5, 1 }, anchor = { 0.5, 1 } }, area)
		t.expect(math.abs(r.x - 156) < 1e-6 and math.abs(r.y - 739.5) < 1e-6, `{r.x},{r.y}`)
		t.expect(math.abs(r.width - 78) < 1e-6 and math.abs(r.height - 70.5) < 1e-6)
		local third = Fit.rect(
			{ size = { 0.1, 0.1 }, pos = { 0, 0 }, anchor = { 0, 0 }, step = { 0, 0.1 } },
			area,
			3
		)
		t.expect(math.abs(third.y - (105 + 0.2 * 705)) < 1e-6, "a stack steps per item")
	end)

	t.test("a HUD inside the safe area with big tap targets passes everywhere", function()
		local hud = {
			cash = { size = { 0.4, 0.06 }, pos = { 0.5, 0 }, anchor = { 0.5, 0 } },
			go = { size = { 0.2, 0.08 }, pos = { 0.5, 1 }, anchor = { 0.5, 1 }, tap = true },
			list = {
				size = { 0.2, 0.07 },
				pos = { 0, 0.2 },
				anchor = { 0, 0 },
				step = { 0, 0.08 },
				count = 5,
			},
		}
		local findings = Fit.audit(hud)
		t.expect(#findings == 0, table.concat(findings, "; "))
	end)

	t.test("a landscape-locked audit skips the upright screens and keeps the rest", function()
		local wide =
			{ go = { size = { 0.5, 0.06 }, pos = { 0, 0 }, anchor = { 0, 0 }, text = { 40 } } }
		local all, landscape = Fit.audit(wide), Fit.audit(wide, "landscape")
		t.expect(
			string.find(table.concat(all, ";"), "phone go", 1, true) ~= nil,
			"a portrait phone clips it"
		)
		for _, f in landscape do
			t.expect(not string.find(f, "^phone ") and not string.find(f, "^tabletPortrait "), f)
		end
		t.expect(
			#landscape == #all - #Fit.check(wide, "phone") - #Fit.check(wide, "tabletPortrait")
		)
	end)

	t.test("overflow, a missing anchor and a small tap target are named per screen", function()
		local hud = {
			off = { size = { 0.3, 0.1 }, pos = { 0.9, 0.5 }, anchor = { 0, 0.5 } },
			loose = { size = { 0.1, 0.1 }, pos = { 0, 0 } } :: any,
			tiny = { size = { 0.1, 0.05 }, pos = { 0.5, 0.5 }, anchor = { 0.5, 0.5 }, tap = true },
			stack = {
				size = { 0.1, 0.1 },
				pos = { 0, 0.85 },
				anchor = { 0, 0 },
				step = { 0, 0.1 },
				count = 3,
			},
		}
		local phone = table.concat(Fit.check(hud, "phone"), "; ")
		t.expect(string.find(phone, "phone off: overflows the safe area", 1, true), phone)
		t.expect(string.find(phone, "phone loose: no anchor point", 1, true), phone)
		t.expect(string.find(phone, "phone tiny: touch target 39x35 under 44", 1, true), phone)
		t.expect(string.find(phone, "phone stack[2]: overflows", 1, true), phone)
		t.expect(not string.find(phone, "stack[1]", 1, true), phone)
		local console = table.concat(Fit.check(hud, "console"), "; ")
		t.expect(not string.find(console, "touch target", 1, true), "no touch on a console")
		t.expect(string.find(console, "console off: overflows", 1, true), console)
		t.expect(
			#Fit.audit(hud)
				== #Fit.check(hud, "phone")
					+ #Fit.check(hud, "tablet")
					+ #Fit.check(hud, "console")
		)
	end)

	t.test("screens are a 390x844 phone, a 1024x768 tablet and a 1080p console", function()
		local s = Fit.SCREENS
		t.expect(s.phone.viewport.X == 390 and s.phone.viewport.Y == 844 and s.phone.touch)
		t.expect(s.tablet.viewport.X == 1024 and s.tablet.viewport.Y == 768 and s.tablet.touch)
		t.expect(
			s.console.viewport.X == 1920 and s.console.viewport.Y == 1080 and not s.console.touch
		)
		t.expect(
			s.phone.topLeft.Y >= 58 and s.console.topLeft.X > 0,
			"top bar and title-safe kept clear"
		)
	end)

	t.test(
		"measured slots fail on overlap and clipped text, except within a group (#722)",
		function()
			local hud = {
				a = { size = { 0.5, 0.1 }, pos = { 0, 0 }, anchor = { 0, 0 }, text = { 8 } },
				b = { size = { 0.5, 0.1 }, pos = { 0.3, 0 }, anchor = { 0, 0 }, text = { 8 } },
				shop = { size = { 0.6, 0.3 }, pos = { 0, 0.4 }, anchor = { 0, 0 }, text = { 8 } },
				pets = { size = { 0.6, 0.3 }, pos = { 0, 0.4 }, anchor = { 0, 0 }, text = { 8 } },
				raw = { size = { 0.6, 0.3 }, pos = { 0, 0.4 }, anchor = { 0, 0 } },
				word = { size = { 0.1, 0.1 }, pos = { 0.8, 0.8 }, anchor = { 0, 0 }, text = { 13 } },
				tall = {
					size = { 0.4, 0.02 },
					pos = { 0, 0.9 },
					anchor = { 0, 0 },
					text = { 4, 2 },
				},
			}
			hud.shop.group, hud.pets.group = "panel", "panel"
			local phone = table.concat(Fit.check(hud, "phone"), "; ")
			t.expect(string.find(phone, "phone a overlaps b", 1, true), phone)
			t.expect(not string.find(phone, "pets overlaps shop", 1, true), "a group shares space")
			t.expect(not string.find(phone, "raw", 1, true), "unmeasured slots are not compared")
			-- 39 px holds 13 letters at 14 only if 13 * 0.6 * 14 + 8 = 117 fits; 173 px at 22 needs 180.
			t.expect(string.find(phone, "phone word: clips 13x1 text at 14", 1, true), phone)
			t.expect(string.find(phone, "phone tall: clips 4x2 text at 14", 1, true), phone)
			local console = table.concat(Fit.check(hud, "console"), "; ")
			t.expect(string.find(console, "clips 13x1 text at 22", 1, true), "console reads at 22")
			-- An overlay (an open card) may cover HUD slots, but two overlays may not overlap,
			-- and an overlay still clips like any slot.
			local over = {
				hud = { size = { 0.9, 0.1 }, pos = { 0.05, 0.4 }, anchor = { 0, 0 }, text = { 8 } },
				card = { size = { 0.9, 0.5 }, pos = { 0.05, 0.3 }, anchor = { 0, 0 }, text = { 8 } },
				pop = { size = { 0.5, 0.2 }, pos = { 0.25, 0.35 }, anchor = { 0, 0 }, text = { 8 } },
			}
			over.card.overlay, over.pop.overlay = true, true
			local found = table.concat(Fit.check(over, "phone"), "; ")
			t.expect(not string.find(found, "overlaps hud", 1, true), found)
			t.expect(not string.find(found, "hud overlaps", 1, true), found)
			t.expect(string.find(found, "card overlaps pop", 1, true), "overlays do not stack")
		end
	)

	t.test("phone landscape, upright tablet and laptop lay out measured slots only", function()
		local s = Fit.SCREENS
		t.expect(s.landscape.viewport.X == 844 and s.landscape.viewport.Y == 390)
		t.expect(s.laptop.viewport.X == 1366 and s.laptop.viewport.Y == 768)
		t.expect(s.landscape.touch and not s.laptop.touch and s.landscape.topLeft.X > 0)
		local up = s.tabletPortrait -- #1197: an upright tablet
		t.expect(up.viewport.X == 768 and up.viewport.Y == 1024 and up.touch and up.measuredOnly)
		local flat = { size = { 0.2, 0.08 }, pos = { 0.5, 1 }, anchor = { 0.5, 1 }, tap = true }
		t.expect(#Fit.check({ go = flat }, "landscape") == 0, "unmeasured: phone, tablet, console")
		flat.text = { 2 }
		local found = table.concat(Fit.check({ go = flat }, "landscape"), "; ")
		t.expect(string.find(found, "landscape go: touch target 150x24 under 44", 1, true), found)
	end)

	t.test(
		"overlap has no pixel tolerance; touching slots and the exact line height pass",
		function()
			local area = Fit.SCREENS.phone.viewport.X -- 390 px wide, no side insets
			local function at(x: number, w: number): any
				return { size = { w, 0.1 }, pos = { x, 0 }, anchor = { 0, 0 }, text = { 1 } }
			end
			local touching = { a = at(0, 0.5), b = at(0.5, 0.5) }
			t.expect(#Fit.check(touching, "phone") == 0, table.concat(Fit.check(touching, "phone")))
			local sliver = { a = at(0, 0.5 + 0.4 / area), b = at(0.5, 0.5) }
			local found = table.concat(Fit.check(sliver, "phone"), "; ")
			t.expect(string.find(found, "phone a overlaps b", 1, true), "0.4 px is an overlap")
			local line = Fit.LINE * 14 / 705 -- the phone's safe area is 705 px tall
			local exact =
				{ s = { size = { 0.5, line }, pos = { 0, 0.5 }, anchor = { 0, 0 }, text = { 4 } } }
			t.expect(#Fit.check(exact, "phone") == 0, "a line at 14 needs 17.5 px, no more")
			exact.s.size[2] = line * 0.99
			t.expect(#Fit.check(exact, "phone") == 1, "just under it clips")
		end
	)
end
