-- RebirthSheet (#1145): the rebirth ceremony's art under the Lune roblox fake — a full-bleed,
-- text-free skip button, two halves folded open, and a stamp that reads on the paper.
local roblox = require("@lune/roblox")
local Sheet = require("../templates/simulator/src/client/ui/RebirthSheet")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("a full-bleed, text-free ImageButton with a 44 pt floor, built hidden", function()
		local s = Sheet.build(roblox, Theme, { phone = true })
		t.expect(s.root.ClassName == "ImageButton" and not s.root.Visible)
		t.expect(s.root.Size.X.Scale == 1 and s.root.Size.Y.Scale == 1, "covers the screen")
		local floor = s.root:FindFirstChildOfClass("UISizeConstraint") :: any
		t.expect(floor and floor.MinSize.X >= 44 and floor.MinSize.Y >= 44)
		t.expect(s.root.Image == "" and s.root.ImageTransparency == 1, "no stray art")
	end)

	t.test("the halves start folded open and shade toward the crease", function()
		local s = Sheet.build(roblox, Theme, { phone = true })
		t.expect(s.top.Size.Y.Scale == 0 and s.bottom.Size.Y.Scale == 0, "out of the way")
		t.expect(s.top.AnchorPoint.Y == 0 and s.bottom.AnchorPoint.Y == 1, "from each edge")
		local a = s.top:FindFirstChildOfClass("UIGradient") :: any
		local b = s.bottom:FindFirstChildOfClass("UIGradient") :: any
		t.expect(a and b and a.Rotation == -b.Rotation, "mirrored shading")
	end)

	t.test("phone text is fixed and 14 up; the stamp number scales within bounds", function()
		local s = Sheet.build(roblox, Theme, { phone = true })
		for _, d in s.root:GetDescendants() do
			if d:IsA("TextLabel") and d ~= s.number then
				t.expect(not d.TextScaled and d.TextSize >= 14, `{d:GetFullName()} fixed`)
			end
		end
		local cap = s.number:FindFirstChildOfClass("UITextSizeConstraint") :: any
		t.expect(s.number.TextScaled and cap and cap.MinTextSize >= 14, "a bounded short word")
	end)

	t.test("the red stamp reads on the paper, and an event's tokens restyle it", function()
		local tokens = Theme.event(Theme.base, "#7a4fd0")
		local s = Sheet.build(roblox, Theme, { tokens = tokens })
		t.expect(Theme.contrast(tokens.close, tokens.paper) >= 3, "large-text AA")
		t.expect(s.number.TextColor3:ToHex():lower() == tokens.close:sub(2), "stamp ink")
		local kraft = s.crease.BackgroundColor3:ToHex():lower()
		t.expect(kraft == tokens.kraft:sub(2), "the crease takes the event's kraft")
	end)
end
