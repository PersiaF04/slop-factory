-- The #1133 phone layout (844x390 landscape, 390x844 portrait, tablet): counters top-left,
-- the menu rail on the left edge, Train bottom-right above the touch jump button, no HUD
-- button over the jump button, and menu cards at 0.92 of the safe area.
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Slots = require("../templates/simulator/src/shared/Slots")
local Layers = require("../templates/simulator/src/client/ui/Layers")
local Sheet = require("../templates/simulator/src/shared/Sheet")

-- Roblox's touch jump button (PlayerModule TouchJump): 70 px at (1,-95, 1,-90) when the
-- screen's short side is at most 500 px, else 120 px at (1,-170, 1,-210).
local function jump(v: Layout.Vec): Layout.Rect
	local small = math.min(v.X, v.Y) <= 500
	local size, dx, dy =
		if small then 70 else 120, if small then 95 else 170, if small then 90 else 210
	return { x = v.X - dx, y = v.Y - dy, width = size, height = size }
end

local function overlaps(a: Layout.Rect, b: Layout.Rect): boolean
	local w = math.min(a.x + a.width, b.x + b.width) - math.max(a.x, b.x)
	local h = math.min(a.y + a.height, b.y + b.height) - math.max(a.y, b.y)
	return w > 0 and h > 0
end

local TOUCH = { "phone", "landscape", "tablet" }
local function area(name: string): Layout.Rect
	local s = Fit.SCREENS[name]
	return Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
end

return function(t)
	t.test("no main-HUD slot covers the touch jump button", function()
		for _, screen in TOUCH do
			local j = jump(Fit.SCREENS[screen].viewport)
			for name, slot in Slots :: any do
				if slot.overlay or slot.desktop then
					continue -- cards and pop-ups close; AFK and dune HUDs are their own places;
					-- the desktop minimap card (#1200) is never drawn on a touch screen
				end
				for i = 1, slot.count or 1 do
					local r = Fit.rect(slot, area(screen), i)
					t.expect(not overlaps(r, j), `{screen}: {name} covers the jump button`)
				end
			end
		end
	end)

	t.test("Train sits bottom-right, right above the jump button", function()
		for _, screen in TOUCH do
			local a, j = area(screen), jump(Fit.SCREENS[screen].viewport)
			local r = Fit.rect(Slots.train, a, 1)
			t.expect(r.x + r.width / 2 > a.x + a.width / 2, `{screen}: Train is right of centre`)
			t.expect(r.y + r.height <= j.y and j.y - (r.y + r.height) < a.height * 0.25, screen)
			t.expect(Slots.train.tap and r.height >= Layers.MIN_TOUCH, `{screen}: 44 pt Train`)
		end
	end)

	t.test("counters top-left, the menu rail on the left edge", function()
		for _, name in { "level", "bar" } do
			local s = Slots[name]
			t.expect(s.anchor[1] == 0 and s.pos[1] <= 0.05 and s.pos[2] <= 0.15, name)
		end
		for _, name in { "shopButton", "petsButton", "sessionButton", "perksButton" } do
			local s = Slots[name]
			t.expect(s.pos[1] - s.anchor[1] * s.size[1] <= 0.05, `{name} is on the left rail`)
		end
	end)

	t.test("the action stack sits on the right, right above Train (#1206)", function()
		for _, screen in TOUCH do
			local a = area(screen)
			local r, train = Fit.rect(Slots.actionStack, a, 1), Fit.rect(Slots.train, a, 1)
			t.expect(r.x >= a.x + a.width / 2 and r.x + r.width >= a.x + a.width - 0.5, screen)
			t.expect(r.y + r.height <= train.y + 1e-6, `{screen}: the stack ends above Train`)
		end
	end)

	t.test("menu cards are 0.92 of the safe area, centred", function()
		local p = Slots.panel
		t.expect(p.size[1] == Layers.PANEL.scale and p.size[2] == Layers.PANEL.scale, "0.92")
		t.expect(p.pos[1] == 0.5 and p.pos[2] == 0.5 and p.anchor[1] == 0.5, "centred")
	end)

	t.test("upright, menu cards are full-width bottom sheets in thumb reach (#1197)", function()
		local s = Slots.sheet
		t.expect(s.size[2] == Sheet.HEIGHT and s.overlay and s.group == Slots.panel.group, "a card")
		for _, screen in { "phone", "tabletPortrait" } do
			local v = Fit.SCREENS[screen].viewport
			t.expect(Sheet.portrait(v.X, v.Y), `{screen} is upright`)
			local a = area(screen)
			local r = Fit.rect(s, a)
			t.expect(r.width == a.width and r.x == a.x, `{screen}: the sheet spans the safe area`)
			t.expect(math.abs(r.y + r.height - (a.y + a.height)) < 1e-6, `{screen}: on the bottom`)
		end
		-- A phone's whole sheet, its grab handle and close included, sits below the top third.
		local phone = Fit.SCREENS.phone.viewport
		t.expect(Fit.rect(s, area("phone")).y >= phone.Y * Sheet.THUMB, "the sheet is in reach")
		local flat = Fit.SCREENS.landscape.viewport
		t.expect(not Sheet.portrait(flat.X, flat.Y), "a landscape phone keeps the centred card")
	end)

	t.test("upright, every main-HUD button sits below the phone's top third (#1197)", function()
		local phone = Fit.SCREENS.phone.viewport
		for name, slot in Slots :: any do
			if slot.tap and not slot.overlay then
				for i = 1, slot.count or 1 do
					local r = Fit.rect(slot, area("phone"), i)
					t.expect(r.y >= phone.Y * Sheet.THUMB, `{name} is out of thumb reach`)
				end
			end
		end
	end)
	t.test(
		"the minimaps keep clear: the dune strip of its counter and Wurm chip (#1200)",
		function()
			local c = Slots.duneCompass
			t.expect(c.dune and c.overlay and not c.tap and not Slots.compass.tap, "display only")
			for screen in Fit.SCREENS do
				local r = Fit.rect(c, area(screen))
				for _, other in { "duneBar", "duneBoss", "duneNotice" } do
					t.expect(
						not overlaps(r, Fit.rect(Slots[other], area(screen))),
						`{screen}: {other}`
					)
				end
			end
		end
	)
end
