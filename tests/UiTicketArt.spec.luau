-- Streak calendar ticket art (#1183): original paper shapes on the Theme tokens, built under
-- the Lune roblox fake; each state paints the ticket so only today's takes a tap.
local roblox = require("@lune/roblox")
local TicketArt = require("../templates/simulator/src/client/ui/TicketArt")
local Theme = require("../templates/simulator/src/shared/Theme")

local function kit(phone: boolean?)
	return TicketArt.new(roblox, { theme = Theme, Font = roblox.Font, phone = phone })
end

return function(t)
	t.test("a ticket has a stub, perforation, reward, footer and a hidden stamp", function()
		local art = kit(true)
		local row = art.box("Row", 340, 100, nil, nil)
		local tk = art.ticket(3, false, "Claimed", row)
		t.expect(tk.hit.Name == "Ticket3" and tk.hit.Parent == row)
		t.expect(#tk.hit.Face.Perforation:GetChildren() == 7, "six dots and their layout")
		t.expect(tk.stamp.Ink.Text == "Claimed" and tk.stamp.Rotation ~= 0)
		t.expect(tk.day.TextSize >= 14 and not tk.day.TextScaled, "fixed type, 14 or more")
		t.expect(art.ticket(7, true, "Claimed", row).hit.Size.X.Scale == 0.5, "the big one is wide")
	end)

	t.test("only today's ticket is tappable and selectable; claimed ones are stamped", function()
		local art = kit()
		local tk = art.ticket(1, false, "Claimed", nil)
		art.paint(tk, "today", false, "Claim")
		t.expect(tk.hit.Active and tk.hit.Selectable and not tk.stamp.Visible)
		t.expect(tk.edge.Thickness == Theme.stroke.bold and tk.foot.Text == "Claim")
		t.expect(tk.foot.BackgroundTransparency == 0)
		art.paint(tk, "claimed", false, "")
		t.expect(tk.stamp.Visible and not tk.hit.Active and not tk.hit.Selectable)
		for _, state in { "next", "locked" } do
			art.paint(tk, state, false, "")
			t.expect(not tk.stamp.Visible and not tk.hit.Active, state)
		end
	end)

	t.test("ticket text reads on its paper, and the big prize is gold until claimed", function()
		local art = kit()
		local big = art.ticket(7, true, "Claimed", nil)
		art.paint(big, "locked", true, "Big prize")
		local gold = roblox.Color3.fromHex(Theme.mix(Theme.base.premium, Theme.base.kraft, 0.2))
		t.expect(big.hit.BackgroundColor3 == gold, "a locked big prize stays gold")
		local ink = roblox.Color3.fromHex(Theme.textOn(Theme.base, "premium"))
		t.expect(big.reward.TextColor3 == ink and big.foot.Text == "Big prize")
	end)
end
