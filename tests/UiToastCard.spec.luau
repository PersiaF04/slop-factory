-- ToastCard (#1202): one paper toast card — a 44 pt tap, paper face, ink outline (no shadow), colour
-- tab and ink text — restyled by paint() for its place in the deck without building anything.
local roblox = require("@lune/roblox")
local ToastCard = require("../templates/simulator/src/client/ui/ToastCard")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("a card builds its paper art once and paints its rank", function()
		local env = { rbx = roblox, theme = Theme, phone = true }
		local root = roblox.Instance.new("Frame")
		local card = ToastCard.new(env, root, 2)
		t.expect(card.hit.Name == "Toast2" and card.hit.Parent == root and not card.hit.Visible)
		t.expect(card.hit:FindFirstChildOfClass("UISizeConstraint").MinSize.Y >= 44, "a 44 pt tap")
		t.expect( -- flat: no drop shadow (Persia, 12-27: "genuine ai slop")
			not card.hit:FindFirstChild("Shadow") and card.face:FindFirstChildOfClass("UIStroke"),
			"outline, no shadow"
		)
		t.expect(card.label.TextSize >= 14, "never below 14 on a phone")
		local built = #root:GetDescendants()
		ToastCard.paint(env, card, { text = "Ana pulled a Legendary!", colour = "#ffd43b" }, 1)
		t.expect(card.label.Text == "Ana pulled a Legendary!" and card.label.TextTransparency == 0)
		t.expect(card.tab.BackgroundColor3:ToHex():lower() == "ffd43b", "its colour on the tab")
		t.expect(card.face.BackgroundColor3:ToHex():lower() == Theme.base.paper:sub(2), "paper")
		local top = card.hit.ZIndex
		ToastCard.paint(env, card, { text = "Daily: +50" }, 3)
		t.expect(card.label.TextTransparency == 1 and card.hit.ZIndex < top, "a waiting card")
		t.expect(card.tab.BackgroundColor3:ToHex():lower() == Theme.base.accent:sub(2), "accent")
		t.expect(#root:GetDescendants() == built, "paint never builds")
	end)
end
