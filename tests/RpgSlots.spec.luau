-- Rpg HUD slots (#735): every slot fits each Fit screen, and no two slots overlap except
-- panels, which share one place because only one is open at a time.
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Slots = require("../templates/rpg/src/shared/Slots")
local Rules = require("../templates/rpg/src/shared/Rules")
local GoalRail = require("../packages/framework/src/GoalRail")

return function(t)
	t.test("slots fit every screen and stacks match the HUD", function()
		local findings = Fit.audit(Slots :: any)
		t.expect(#findings == 0, table.concat(findings, "; "))
		t.expect(Slots.goals.count == GoalRail.MAX_SLOTS, "one rail slot per GoalRail slot")
		t.expect(Slots.stats.count == #Rules.STATS, "one stat button per stat")
		t.expect(Slots.menu.count == Slots.more.count, "two menu rows")
	end)

	t.test("no two slots overlap on any screen, panels apart", function()
		for _, screenName in Fit.ORDER do
			local screen = Fit.SCREENS[screenName]
			local area = Layout.safeArea(screen.viewport, screen.topLeft, screen.bottomRight)
			local placed = {}
			for name, slot in Slots :: any do
				for i = 1, slot.count or 1 do
					local rect = Fit.rect(slot, area, i)
					table.insert(placed, { label = `{name}[{i}]`, slot = slot, rect = rect })
				end
			end
			for a = 1, #placed do
				for b = a + 1, #placed do
					local p, q = placed[a], placed[b]
					local w = math.min(p.rect.x + p.rect.width, q.rect.x + q.rect.width)
						- math.max(p.rect.x, q.rect.x)
					local h = math.min(p.rect.y + p.rect.height, q.rect.y + q.rect.height)
						- math.max(p.rect.y, q.rect.y)
					local grouped = p.slot.group ~= nil and p.slot.group == q.slot.group
					t.expect(
						grouped or w <= 0.5 or h <= 0.5,
						`{screenName}: {p.label} overlaps {q.label}`
					)
				end
			end
		end
	end)
end
