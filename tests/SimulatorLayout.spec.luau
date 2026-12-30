-- The phone layout (Persia's 12-27 round, replacing #1133's): counters top-left, the menu as a
-- 2x2 block of tiles on the left, Train at the bottom centre, the action column on the right
-- with the touch jump button under it, no HUD button over the jump button, and menu cards at
-- 0.92 of the safe area. The game is landscape-only (shared/Orientation), so the touch
-- screens checked are the landscape phone and the tablet.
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

-- Where client/ui/JumpSkin moves it (12-27): centred under the action column, at the stock
-- height. The column's centre in viewport px; the PlayerModule's size and height are kept.
local function placedJump(screen: string): Layout.Rect
	local v = Fit.SCREENS[screen].viewport
	local s = Fit.SCREENS[screen]
	local a = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
	local col = Fit.rect(Slots.actionStack, a, 1)
	local j = jump(v)
	j.x = col.x + col.width / 2 - j.width / 2
	return j
end

local function overlaps(a: Layout.Rect, b: Layout.Rect): boolean
	local w = math.min(a.x + a.width, b.x + b.width) - math.max(a.x, b.x)
	local h = math.min(a.y + a.height, b.y + b.height) - math.max(a.y, b.y)
	return w > 0 and h > 0
end

local TOUCH = { "landscape", "tablet" }
local Orientation = require("../templates/simulator/src/shared/Orientation")
local function area(name: string): Layout.Rect
	local s = Fit.SCREENS[name]
	return Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
end

return function(t)
	t.test("no main-HUD slot covers the touch jump button, where JumpSkin puts it", function()
		for _, screen in TOUCH do
			local j = placedJump(screen)
			for name, slot in Slots :: any do
				-- The event chips are an overlay but stay up for minutes: they count (12-27).
				if (slot.overlay or slot.desktop) and slot ~= Slots.chips then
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

	t.test("the Defence tutor pill never shares the tray's band (#1893)", function()
		for name in Fit.SCREENS do
			local a = area(name)
			local tutor, tray = Fit.rect(Slots.defenceTutor, a), Fit.rect(Slots.defenceTray, a)
			-- TutorOverlay fixes the pill's height in px off the slot's anchor edge; the
			-- bottom-anchored slot keeps that edge above the tray's top on every screen.
			t.expect(
				tutor.y + tutor.height <= tray.y,
				`{name}: the tutor's bottom edge sits above the tray`
			)
		end
	end)

	t.test("the Defence wave banner sits top-centre, clear of the run's chips (#2034)", function()
		local b = Slots.defenceBanner
		t.expect(b.overlay and b.group == "front" and b.defence and not b.tap, "a front overlay")
		for name in Fit.SCREENS do
			local a = area(name)
			local r = Fit.rect(b, a)
			t.expect(
				r.y + r.height <= a.y + a.height * 0.15,
				`{name}: the banner stays in the top band`
			)
			for _, other in
				{ "defenceWave", "defenceBoss", "defenceNext", "defenceGo", "defencePace" }
			do
				t.expect(
					not overlaps(r, Fit.rect(Slots[other], a)),
					`{name}: the banner covers {other}`
				)
			end
		end
	end)

	t.test("Train sits at the bottom centre, clear of the jump button", function()
		for _, screen in TOUCH do
			local a, j = area(screen), jump(Fit.SCREENS[screen].viewport)
			local r = Fit.rect(Slots.train, a, 1)
			local mid = r.x + r.width / 2 - (a.x + a.width / 2)
			t.expect(math.abs(mid) < 1, `{screen}: Train is centred`)
			t.expect(r.y + r.height >= a.y + a.height * 0.95, `{screen}: Train is on the bottom`)
			t.expect(r.x + r.width <= j.x, `{screen}: Train is left of the jump button`)
			t.expect(
				r.x + r.width <= placedJump(screen).x,
				`{screen}: and of where JumpSkin puts it`
			)
			t.expect(Slots.train.tap and r.height >= Layers.MIN_TOUCH, `{screen}: 44 pt Train`)
		end
	end)

	t.test("counters top-left, the menu rail on the left edge", function()
		for _, name in { "level", "bar" } do
			local s = Slots[name]
			t.expect(s.anchor[1] == 0 and s.pos[1] <= 0.05 and s.pos[2] <= 0.15, name)
		end
		local lefts = {}
		for _, name in { "shopButton", "petsButton", "sessionButton", "perksButton" } do
			local s = Slots[name]
			local left = s.pos[1] - s.anchor[1] * s.size[1]
			t.expect(left <= 0.05 or left + s.size[1] <= 0.25, `{name} is in the left block`)
			lefts[left] = true
		end
		local columns = 0
		for _ in lefts do
			columns += 1
		end
		t.expect(columns == 2, "the menu is two columns of tiles")
	end)

	t.test("the action stack sits on the right, above the jump button (#1206)", function()
		for _, screen in TOUCH do
			local a, j = area(screen), jump(Fit.SCREENS[screen].viewport)
			local r = Fit.rect(Slots.actionStack, a, 1)
			t.expect(r.x >= a.x + a.width * 0.75, `{screen}: the stack is on the right`)
			t.expect(r.y + r.height <= j.y, `{screen}: the stack ends above the jump button`)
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

	t.test(
		"the dune place's Back is a corner chip; Shop/Quests are the hub's menu tiles (#1164)",
		function()
			local back = Slots.duneBack
			t.expect(back.pos[1] - back.anchor[1] * back.size[1] <= 0.05, "Back on the left edge")
			t.expect(back.size[1] <= 0.2 and back.size[2] <= 0.15, "Back is small, not a banner")
			local bar = Slots.duneBar
			t.expect(
				back.pos[2] - back.size[2] >= bar.pos[2] + bar.size[2],
				"Back sits under the Spice counter"
			)
			for _, name in { "duneShop", "duneQuests" } do
				local s = Slots[name]
				local left = s.pos[1] - s.anchor[1] * s.size[1]
				t.expect(left <= 0.05 and s.size[1] <= 0.12, `{name} is a menu-column tile`)
				t.expect(s.size[2] >= 0.17, `{name} keeps the tile's 44pt height`)
			end
		end
	)
	-- #1197's upright thumb-reach rule no longer applies: the game never shows upright (12-27).
	t.test("the HUD is only ever shown in landscape", function()
		t.expect(Orientation == "landscape", "shared/Orientation locks the game to landscape")
	end)
	t.test(
		"the minimaps keep clear: the dune strip of its counter and Wurm chip (#1200)",
		function()
			local c = Slots.duneCompass
			t.expect(c.dune and c.overlay and not c.tap, "display only")
			t.expect(Slots.compass == nil and Slots.minimap == nil, "no simulator minimap (12-26)")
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
