-- One event chip (#1188) under the Lune roblox fake: a paper sheet on an ink shadow, a seat,
-- the label and the timer tag in one row, fixed text never under 14 on a phone, and a pixel
-- cap so it stays chip-sized on a tablet or TV.
local roblox = require("@lune/roblox")
local ChipCard = require("../templates/simulator/src/client/ui/ChipCard")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("a hidden chip: shadow under a paper sheet with an ink rim", function()
		local c = ChipCard.new({ rbx = roblox, theme = Theme, phone = true }, 2)
		t.expect(c.chip.Name == "EventChip2" and not c.chip.Visible, "named, hidden until shown")
		t.expect(c.chip:FindFirstChild("Shadow") and c.card.Parent == c.chip, "a lifted sheet")
		t.expect(c.card.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.paper), "paper")
		t.expect(c.rim.Color == roblox.Color3.fromHex(Theme.base.ink), "an ink rim")
		local cap = c.chip:FindFirstChildOfClass("UISizeConstraint") :: any
		t.expect(cap and cap.MaxSize.X == ChipCard.WIDTH, "chip-sized on a big screen")
	end)

	t.test("one row: seat, filling label, then the timer tag", function()
		local c = ChipCard.new({ rbx = roblox, theme = Theme, phone = true }, 1)
		t.expect(c.card:FindFirstChildOfClass("UIListLayout"), "laid out in a row")
		t.expect(c.seat:FindFirstChildOfClass("UIAspectRatioConstraint"), "a square seat")
		t.expect(c.label.LayoutOrder < c.tag.LayoutOrder, "label before the tag")
		t.expect(c.label:FindFirstChildOfClass("UIFlexItem"), "the label fills the middle")
		t.expect(
			c.timer.Parent == c.tag and math.abs(c.tag.Size.X.Scale - ChipCard.TAG) < 1e-4,
			"tag"
		)
	end)

	t.test("fixed text, never scaled, 14 or more on a phone", function()
		for _, phone in { true, false } do
			local c = ChipCard.new({ rbx = roblox, theme = Theme, phone = phone }, 1)
			for _, label in { c.label, c.timer } do
				t.expect(not label.TextScaled and label.TextSize >= 14, label.Name)
				t.expect(label.TextSize == Theme.size("label", phone), "the label role's size")
			end
		end
	end)
end
