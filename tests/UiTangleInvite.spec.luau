-- TangleInvite (#1756 T3, #1827): the offer card names the inviter, shows their rank tier
-- and answers yes/no through the injected intents; the countdown lapses the card; clear
-- hides everything.
local FakeUi = require("./FakeUi")
local TangleMatch = require("../templates/simulator/src/shared/TangleMatch")
local TangleInvite = require("../templates/simulator/src/client/ui/TangleInvite")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local rbx, made = FakeUi.world()
	local calls, drains, delays = {}, {}, {}
	local inv = TangleInvite.mount({
		rbx = rbx,
		theme = Theme,
		Fit = { apply = function() end },
		slot = {},
		layer = {},
		delay = function(_t: number, f: any)
			table.insert(delays, f)
		end,
		phone = true,
		S = TangleMatch,
		ring = function()
			return {
				drain = function(t)
					table.insert(drains, t)
				end,
				stop = function() end,
				fill = function() end,
			}
		end,
		answer = function(id, yes)
			table.insert(calls, { "answer", id, yes })
		end,
	})
	return { inv = inv, made = made, calls = calls, drains = drains, delays = delays }
end

local function find(r: any, name: string): any
	for _, n in r.made do
		if n.Name == name then
			return n
		end
	end
	return nil
end

return function(t)
	t.test("the offer card names the inviter, shows their tier, and answers", function()
		local r = rig()
		r.inv.offer({ fromId = 9, name = "Sky Ace", rating = 1120 })
		t.expect(find(r, "Title").Text == "Sky Ace wants to duel", "the title")
		t.expect(find(r, "Tier"):FindFirstChild("Text").Text == "Silk", "tier chip")
		find(r, "Accept").Activated:Fire()
		local last = r.calls[#r.calls]
		t.expect(last[1] == "answer" and last[2] == 9 and last[3] == true, "accept answers yes")
		t.expect(r.inv.card.Visible == false, "the card hides after the answer")
	end)

	t.test("decline answers no, the card lapses with its ring, clear hides all", function()
		local r = rig()
		r.inv.offer({ fromId = 9, name = "Sky Ace", rating = 1000 })
		find(r, "Decline").Activated:Fire()
		t.expect(r.calls[1][3] == false, "decline answers no")
		r.inv.offer({ fromId = 9, name = "Sky Ace", rating = 1000 })
		for _, f in r.delays do
			f()
		end
		t.expect(r.inv.card.Visible == false, "the invite lapses with the ring")
		r.inv.offer({ fromId = 9, name = "Sky Ace", rating = 1000 })
		r.inv.clear()
		t.expect(r.inv.card.Visible == false, "clear hides the card")
	end)
end
