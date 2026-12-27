-- ActionStack (#1206): the right-hand stack's tiles fit every screen at 44 pt, keep off the
-- world centre on phones, and read their dots and Rebirth fill right.
local ActionStack = require("../templates/simulator/src/shared/ActionStack")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")

local function block(screenName: string): (Layout.Rect, Layout.Rect, any)
	local s = Fit.SCREENS[screenName]
	local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
	return Fit.rect(ActionStack.SLOT :: any, area), area, s
end

local function clear(a: Layout.Rect, b: Layout.Rect): boolean
	local w = math.min(a.x + a.width, b.x + b.width) - math.max(a.x, b.x)
	local h = math.min(a.y + a.height, b.y + b.height) - math.max(a.y, b.y)
	return w <= 1e-6 or h <= 1e-6
end

return function(t)
	-- Four tiles since Friends joined the column (Persia, 12-27), on the landscape screens the
	-- game shows (shared/Orientation): the upright phone and tablet never happen.
	t.test(
		"every landscape screen: four tiles, 44 pt, labels fit, inside the block, apart",
		function()
			for _, name in Fit.ORDER do
				local v = Fit.SCREENS[name].viewport
				if v.Y > v.X then
					continue
				end
				local r, _, s = block(name)
				local cells, ok = ActionStack.cells(r.width, r.height, s.minText)
				t.expect(
					ok and #cells == #ActionStack.ORDER and #cells == 4,
					`{name}: the stack fits`
				)
				for i, c in cells do
					t.expect(c.width >= ActionStack.minWidth(s.minText), `{name} {i}: label fits`)
					t.expect(c.height >= ActionStack.MIN, `{name} {i}: 44 pt tall`)
					t.expect(
						c.width <= ActionStack.MAX[1] * 2 + ActionStack.GAP,
						`{name} {i}: capped`
					)
					t.expect(c.height <= ActionStack.MAX[2], `{name} {i}: capped tall`)
					t.expect(c.x >= -1e-6 and c.y >= -1e-6, `{name} {i}: inside the block`)
					t.expect(c.x + c.width <= r.width + 1e-6 and c.y + c.height <= r.height + 1e-6)
					for j = i + 1, #cells do
						t.expect(clear(c, cells[j]), `{name}: tiles {i} and {j} apart`)
					end
				end
			end
		end
	)

	t.test("a column when tall, a row when wide; Friends at the top of the column", function()
		local r, _, s = block("landscape")
		local col = ActionStack.cells(r.width, r.height, s.minText)
		t.expect(ActionStack.ORDER[1] == "friends", "Friends, Rebirth, Quests, Journey")
		for i = 2, #col do
			t.expect(col[i].x == col[1].x and col[i].y > col[i - 1].y, `landscape: tile {i} below`)
		end
		t.expect(math.abs(col[1].x + col[1].width - r.width) < 1e-6, "hugs the right edge")
		t.expect(math.abs(col[#col].y + col[#col].height - r.height) < 1e-6, "on the block's foot")
		local row = ActionStack.cells(400, 60, s.minText)
		t.expect(row[1].y == row[2].y and row[1].x < row[2].x, "a wide block is one row")
	end)

	t.test("on phones the stack keeps off the world centre, right of it", function()
		for _, name in { "phone", "landscape" } do
			local r, area = block(name)
			local c = ActionStack.CENTRE
			local centre = {
				x = area.x + c[1] * area.width,
				y = area.y + c[2] * area.height,
				width = (c[3] - c[1]) * area.width,
				height = (c[4] - c[2]) * area.height,
			}
			t.expect(clear(r, centre), `{name}: clear of the world centre`)
			t.expect(r.x >= centre.x + centre.width - 1e-6, `{name}: right of it`)
		end
	end)

	t.test("too small a block reports not ok", function()
		local _, ok = ActionStack.cells(60, 30, 14)
		t.expect(not ok, "30 px cannot hold a 44 pt tile")
	end)

	t.test("dots: a count capped at 9+, ! for a flag, nil for none", function()
		t.expect(ActionStack.dot(3) == "3" and ActionStack.dot(9) == "9")
		t.expect(ActionStack.dot(10) == "9+" and ActionStack.dot(2.7) == "2")
		t.expect(ActionStack.dot(true) == "!")
		t.expect(ActionStack.dot(0) == nil and ActionStack.dot(false) == nil)
		t.expect(ActionStack.dot(nil) == nil and ActionStack.dot(0.5) == nil)
	end)

	t.test("Rebirth glows once the balance covers the cost, and fills toward it", function()
		local ready, fill = ActionStack.rebirth(1000, 250)
		t.expect(not ready and fill == 0.25, "a quarter of the way")
		ready, fill = ActionStack.rebirth(1000, 1000)
		t.expect(ready and fill == 1, "exactly the cost is ready")
		ready, fill = ActionStack.rebirth(1000, 5000)
		t.expect(ready and fill == 1, "the fill caps")
		ready, fill = ActionStack.rebirth(1000, -5)
		t.expect(not ready and fill == 0, "never below empty")
		t.expect((ActionStack.rebirth(0, 0)), "a free rebirth is ready")
	end)
end
