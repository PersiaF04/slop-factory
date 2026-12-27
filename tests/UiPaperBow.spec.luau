-- PaperBow (#1139): one drawn paper bow under the Lune roblox fake — two inked diamond wings
-- either side of an ink knot, unlit paper, lit green, the goal bow gold.
local roblox = require("@lune/roblox")
local PaperBow = require("../templates/simulator/src/client/ui/PaperBow")
local Theme = require("../templates/simulator/src/shared/Theme")

local function hex(colour: string): any
	return roblox.Color3.fromHex(colour)
end

return function(t)
	t.test("two diamond wings either side of a round ink knot, no text", function()
		local bow = PaperBow.new({ rbx = roblox }, { theme = Theme, name = "Bow3" })
		local l, r, knot = bow.root.WingL, bow.root.WingR, bow.root.Knot
		t.expect(bow.root.Name == "Bow3" and bow.root.BackgroundTransparency == 1)
		t.expect(l.Rotation == 45 and r.Rotation == 45, "diamonds")
		t.expect(l.Position.X.Scale < 0.5 and r.Position.X.Scale > 0.5, "one each side")
		t.expect(l:FindFirstChildOfClass("UIStroke").Color == hex(Theme.base.ink), "inked edge")
		t.expect(knot.ZIndex > l.ZIndex and knot:FindFirstChildOfClass("UICorner") ~= nil)
		t.expect(bow.root:FindFirstChildOfClass("TextLabel") == nil)
		-- the wings meet under the knot instead of floating apart
		local gap = r.Position.X.Scale - l.Position.X.Scale
		t.expect(gap < PaperBow.WING * 1.41, "the diamonds overlap at the centre")
	end)

	t.test("unlit paper, lit green, the goal bow gold", function()
		local bow = PaperBow.new({ rbx = roblox }, { theme = Theme })
		t.expect(not bow.lit and bow.root.WingL.BackgroundColor3 == hex(Theme.base.paper))
		bow.paint(true)
		t.expect(bow.lit and bow.root.WingR.BackgroundColor3 == hex(Theme.base.buy))
		local goal = PaperBow.new({ rbx = roblox }, { theme = Theme, goal = true })
		goal.paint(true)
		t.expect(goal.root.WingL.BackgroundColor3 == hex(Theme.base.premium), "gold goal")
		goal.paint(false)
		t.expect(goal.root.WingL.BackgroundColor3 == hex(Theme.base.paper))
	end)

	t.test("tokens restyle it, so an event theme needs no code", function()
		local tokens = Theme.derive(Theme.base, { ink = "#3a1f5c", buy = "#22aa88" })
		local bow = PaperBow.new({ rbx = roblox }, { theme = Theme, tokens = tokens })
		bow.paint(true)
		t.expect(bow.root.Knot.BackgroundColor3 == hex(tokens.ink))
		t.expect(bow.root.WingL.BackgroundColor3 == hex(tokens.buy))
	end)
end
