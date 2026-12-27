-- shared/PanelFold (#1207): every menu card unfolds open and folds shut on one blank sheet, with
-- the world dimmed and blurred behind it (dim only on Effects: Lite).
local Motion = require("../templates/simulator/src/client/ui/Motion")
local PanelFold = require("../templates/simulator/src/shared/PanelFold")
local Sheet = require("../templates/simulator/src/shared/Sheet")

local CARD = { x = 100, y = 40, w = 300, h = 201 }

local function same(a, b): boolean
	return a.x == b.x and a.y == b.y and a.w == b.w and a.h == b.h
end

return function(t)
	t.test("shut: two halves meet on the crease and cover the whole card", function()
		local f = PanelFold.shut(CARD)
		t.expect(f.top.y == CARD.y and f.top.h == 100.5, "the top half hangs from the top edge")
		t.expect(f.bottom.y == f.top.y + f.top.h, "the bottom half starts on the crease")
		t.expect(f.bottom.y + f.bottom.h == CARD.y + CARD.h, "and ends on the bottom edge")
		t.expect(f.top.x == CARD.x and f.top.w == CARD.w and f.bottom.w == CARD.w, "full width")
	end)

	t.test(
		"unfold parts the halves to the outer edges, fold flattens them on the crease",
		function()
			local open = PanelFold.parted(CARD, "unfold")
			t.expect(open.top.h == 0 and open.bottom.h == 0, "both halves end flat")
			t.expect(
				open.top.y == CARD.y and open.bottom.y == CARD.y + CARD.h,
				"at the outer edges"
			)
			local folded = PanelFold.parted(CARD, "fold")
			local crease = CARD.y + CARD.h / 2
			t.expect(folded.top.y == crease and folded.bottom.y == crease, "on the crease")
			t.expect(folded.top.h == 0 and folded.bottom.h == 0 and folded.top.w == CARD.w)
			t.expect(
				same(PanelFold.parted(CARD, "unfold").top, open.top),
				"pure: same in, same out"
			)
		end
	)

	t.test("haze: dim and blur while open, dim only on Lite, clear when shut", function()
		local full, lite, shut =
			PanelFold.haze(true, false), PanelFold.haze(true, true), PanelFold.haze(false, false)
		t.expect(full.dim == Sheet.DIM and full.blur == PanelFold.BLUR and full.focus, "full")
		t.expect(full.blur > 0 and full.blur <= 8, "subtle: the world still reads")
		t.expect(lite.dim == Sheet.DIM and lite.blur == 0 and not lite.focus, "Lite keeps the dim")
		t.expect(shut.dim == 1 and shut.blur == 0 and not shut.focus, "nothing when closed")
		t.expect(PanelFold.SHADE > 0 and PanelFold.SHADE < 1, "the crease shade is translucent")
	end)

	t.test("front: the scrim sits under the visible card drawn highest", function()
		local a = { Visible = true, ZIndex = 30 }
		local b = { Visible = true, ZIndex = 40 }
		local c = { Visible = false, ZIndex = 90 }
		t.expect(PanelFold.front({ a, b, c }) == b, "highest visible")
		t.expect(
			PanelFold.front({ a, { Visible = true, ZIndex = 30 } }) == a,
			"ties keep the first"
		)
		t.expect(PanelFold.front({ c }) == nil and PanelFold.front({}) == nil, "none open")
	end)

	t.test("drawn: only a box with area folds", function()
		t.expect(PanelFold.drawn(CARD) and not PanelFold.drawn({ x = 0, y = 0, w = 300, h = 0 }))
		t.expect(not PanelFold.drawn({ x = 0, y = 0, w = 0, h = 200 }), "a hidden card's zero box")
	end)

	t.test("the panel presets are short UI tweens: unfold eases out, fold eases in", function()
		local u, f = Motion.PRESET.panelUnfold, Motion.PRESET.panelFold
		t.expect(u.direction == "Out" and f.direction == "In", "out to open, in to close")
		t.expect(f.time < u.time and u.time <= 0.18, "closing is quicker than opening")
		t.expect(Motion.REBIRTH.panelUnfold == nil and Motion.REBIRTH.panelFold == nil, "unique")
	end)

	t.test("the client mounts PanelFx on every card, with the sheet's own close", function()
		local fs = require("@lune/fs")
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local exclusive = string.find(client, "Panels.exclusive(roots", 1, true)
		local mount = string.find(
			client,
			"require(script.ui.PanelFx).mount(env, roots, require(script.ui.PanelSheet).mount(env, roots))",
			1,
			true
		)
		t.expect(exclusive and mount and mount > exclusive, "mounted after the last root")
		local view = fs.readFile("templates/simulator/src/client/ui/PanelFx.luau")
		for name in string.gmatch(view, 'motion%.tween%([^,]+, "(%a+)"') do
			t.expect((Motion.PRESET :: any)[name], `no Motion preset {name}`)
		end
		t.expect(string.find(view, '"panelUnfold" else "panelFold"', 1, true), "both panel presets")
		t.expect(string.find(view, "Active = true", 1, true), "the scrim sinks world input")
		local sheet = fs.readFile("templates/simulator/src/client/ui/PanelSheet.luau")
		t.expect(not string.find(sheet, "Scrim", 1, true), "one scrim: the sheet uses PanelFx's")
	end)
end
