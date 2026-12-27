-- PaperKit (#1180): the quest board's paper builders and drawn reward glyphs, on Theme tokens.
local roblox = require("@lune/roblox")
local PaperKit = require("../templates/simulator/src/client/ui/PaperKit")
local QuestBoard = require("../templates/simulator/src/shared/QuestBoard")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	local k = PaperKit.new({ rbx = roblox, theme = Theme, phone = true })

	t.test("box: a token colour, a radius and an ink outline; nil colour is clear", function()
		local b = k.box(nil, Theme.base.paper, -1, Theme.stroke.regular)
		t.expect(b.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.paper))
		t.expect(b:FindFirstChildOfClass("UICorner").CornerRadius.Scale == 1, "fully round")
		local s = b:FindFirstChildOfClass("UIStroke")
		t.expect(
			s.Thickness == Theme.stroke.regular and s.Color == roblox.Color3.fromHex(Theme.base.ink)
		)
		t.expect(
			k.box(nil).BackgroundTransparency == 1
				and k.box(nil):FindFirstChildOfClass("UIStroke") == nil
		)
	end)

	t.test("labels keep the phone type floor and never scale text", function()
		for _, role in { "heading", "number", "label", "body" } do
			local l = k.label(nil, role, Theme.base.ink)
			t.expect(l.TextSize == Theme.size(role, true) and l.TextSize >= 14 and not l.TextScaled)
		end
		t.expect(k.label(nil, "heading", Theme.base.chalk, "TextButton"):IsA("TextButton"))
	end)

	t.test("square and at place inside the card on Scale and the height", function()
		local f = k.box(nil)
		k.square(f, 0.5, 0.2, 0.8)
		t.expect(f.SizeConstraint == roblox.Enum.SizeConstraint.RelativeYY)
		t.expect(f.AnchorPoint == roblox.Vector2.new(0.5, 0.5) and f.Size.X.Scale == 0.5)
		k.at(f, 1, 0, 1, -12, 0, 4)
		t.expect(f.Position == roblox.UDim2.new(1, -12, 0, 4) and f.AnchorPoint.X == 1)
	end)

	t.test("one drawn glyph per QuestBoard icon, all Frames", function()
		local holder = k.box(nil)
		local glyphs = k.glyphs(holder)
		for _, icon in QuestBoard.ICONS do
			t.expect(glyphs[icon] and glyphs[icon].Parent == holder and glyphs[icon].Name == icon)
		end
		for _, d in holder:GetDescendants() do
			t.expect(d:IsA("Frame") or d:IsA("UICorner") or d:IsA("UIStroke"), d.ClassName)
		end
		t.expect(glyphs.gem.Rotation == 45 and glyphs.coin.Rotation == 0, "the gem is a diamond")
	end)
end
