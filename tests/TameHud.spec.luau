-- The tame HUD (#736): every element sits at a Slots.luau slot that fits phone, tablet and
-- console, and no two on-screen slots overlap there.
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Slots = require("../templates/tame/src/shared/Slots")

-- "a and b" for every pair of slot items whose rects overlap on `screenName`.
local function overlaps(screenName: string): { string }
	local screen = Fit.SCREENS[screenName]
	local area = Layout.safeArea(screen.viewport, screen.topLeft, screen.bottomRight)
	local items = {}
	for name, slot in Slots do
		for i = 1, slot.count or 1 do
			table.insert(items, { name = `{name}[{i}]`, rect = Fit.rect(slot, area, i) })
		end
	end
	table.sort(items, function(a, b)
		return a.name < b.name
	end)
	local found = {}
	for a = 1, #items do
		for b = a + 1, #items do
			local p, q = items[a].rect, items[b].rect
			local apart = p.x + p.width <= q.x + 0.5
				or q.x + q.width <= p.x + 0.5
				or p.y + p.height <= q.y + 0.5
				or q.y + q.height <= p.y + 0.5
			if not apart then
				table.insert(found, `{screenName} {items[a].name} and {items[b].name}`)
			end
		end
	end
	return found
end

return function(t)
	t.test("HUD slots fit phone, tablet and console", function()
		local findings = Fit.audit(Slots)
		t.expect(#findings == 0, table.concat(findings, "; "))
	end)

	t.test("no two HUD slots overlap on any screen", function()
		for _, screenName in Fit.ORDER do
			local found = overlaps(screenName)
			t.expect(#found == 0, table.concat(found, "; "))
		end
	end)

	t.test("one menu button per menu panel, under the panel and the Stop button", function()
		local Rules = require("../templates/tame/src/shared/Rules")
		t.expect(Slots.menu.count == #Rules.MENU, `{Slots.menu.count} menu slots`)
		for _, id in Rules.MENU do
			t.expect(type(Rules.TEXT[id]) == "string", `no menu text for {id}`)
		end
		t.expect(Slots.menu.tap and Slots.menu.pos[2] == 1, "the menu row sits at the bottom")
	end)

	t.test("Stop is the big tap target under the meter", function()
		t.expect(Slots.stop.tap and Slots.stop.size[2] >= 0.1, "Stop is a big tap target")
		t.expect(Slots.stop.pos[2] - Slots.stop.size[2] >= Slots.meter.pos[2] + Slots.meter.size[2])
	end)
end
