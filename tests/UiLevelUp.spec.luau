-- LevelUp card (#1185): the level-up card under the Lune roblox fake — built once and hidden,
-- then filled from a LevelUp.plan with fixed-size phone text.
local roblox = require("@lune/roblox")
local Card = require("../templates/simulator/src/client/ui/LevelUp")
local LevelUp = require("../templates/simulator/src/shared/LevelUp")
local Theme = require("../templates/simulator/src/shared/Theme")

local function plan(from: number, to: number): any
	local tiers = { { at = 0, name = "Paper Diamond" }, { at = 5, name = "Box Kite" } }
	return LevelUp.plan({
		from = from,
		to = to,
		bonus = 0.2,
		every = 5,
		currency = "Breeze",
		tiers = tiers,
	})
end

-- The visible labels' text; every one a fixed size, at least 14 on a phone.
local function labels(root: any): { [string]: boolean }
	local seen = {}
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") and d.Visible then
			seen[d.Text] = true
			assert(d.TextScaled ~= true and d.TextSize >= 14, "fixed phone text, 14 and up")
		end
	end
	return seen
end

return function(t)
	local function card()
		return Card.new(
			{ rbx = roblox, motion = {} },
			{ theme = Theme, rules = LevelUp, phone = true }
		)
	end

	t.test("built once and hidden: a text-free ImageButton with a 44 pt floor", function()
		local c = card()
		t.expect(c.root.ClassName == "ImageButton" and not c.root.Visible)
		local floor = c.root:FindFirstChildOfClass("UISizeConstraint") :: any
		t.expect(floor and floor.MinSize.X >= 44 and floor.MinSize.Y >= 44)
	end)

	t.test("a milestone climb shows badge, ribbon, kicker and both chips", function()
		local c = card()
		c.show(plan(3, 5))
		local seen = labels(c.root)
		t.expect(c.root.Visible and seen["6"] and seen["Level 6"] and seen["Milestone!"])
		t.expect(seen["+40% Breeze per tap"] and seen["New kite: Box Kite"])
	end)

	t.test("a plain climb: no kicker, one chip; refilling keeps no stale text", function()
		local c = card()
		c.show(plan(3, 5))
		c.show(plan(6, 7))
		local seen = labels(c.root)
		t.expect(seen["Level 8"] and seen["+20% Breeze per tap"])
		t.expect(not seen["Milestone!"] and not seen["New kite: Box Kite"] and not seen["Level 6"])
	end)
end
