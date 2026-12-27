-- GateCard (#1193): a zone gate's paper card builds hidden, then draws a gate's state: the
-- price beside the padlock while locked, the travel prompt and no padlock once open.
local roblox = require("@lune/roblox")
local GateCard = require("../templates/simulator/src/client/ui/GateCard")
local Theme = require("../templates/simulator/src/shared/Theme")
local ZoneGates = require("../templates/simulator/src/shared/ZoneGates")

local ZONE = { id = "cliffs", name = "Windy Cliffs", cost = 5000 }

return function(t)
	t.test("a card builds hidden with its prompt and emitter, sized for the device", function()
		local into = roblox.Instance.new("Folder")
		local set = GateCard.new(roblox, Theme, true, into)
		t.expect(set.card.Parent == into and not set.card.Enabled)
		t.expect(set.card.Size.X.Offset == GateCard.SIZE.phone[1])
		t.expect(set.prompt.GamepadKeyCode == roblox.Enum.KeyCode.ButtonX)
		t.expect(set.spark.Rate == 0 and set.prompt.Parent == nil)
		t.expect(set.title.TextSize >= 14 and set.needs.TextSize >= 14, "phone text >= 14")
	end)

	t.test("locked shows price, padlock and a held Unlock; open shows a tap to travel", function()
		local set = GateCard.new(roblox, Theme, false, nil)
		local poor = { open = false, balance = 1000, rebirths = 0 }
		local c = ZoneGates.card(ZONE, "short", poor, "Breeze", tostring)
		GateCard.show(roblox, Theme, set, c, "short", Theme.zoneHue.cliff)
		t.expect(set.title.Text == "Windy Cliffs" and set.price.Text == "5000 Breeze")
		t.expect(set.needs.Text == "Need 4000 more" and set.lock.Visible)
		t.expect(set.needs.TextColor3 == roblox.Color3.fromHex(Theme.base.close))
		t.expect(set.prompt.ActionText == ZoneGates.TEXT.unlock and set.prompt.HoldDuration > 0)
		local open = { open = true, balance = 0, rebirths = 0 }
		c = ZoneGates.card(ZONE, "open", open, "Breeze", tostring)
		GateCard.show(roblox, Theme, set, c, "open", Theme.zoneHue.cliff)
		t.expect(not set.lock.Visible and set.needs.Text == "" and set.price.Text == "Open")
		t.expect(set.prompt.ActionText == ZoneGates.TEXT.travel and set.prompt.HoldDuration == 0)
		local ribbon = set.ribbon.BackgroundColor3:ToHex()
		t.expect(Theme.contrast("#" .. ribbon, Theme.base.chalk) >= Theme.TEXT_CONTRAST - 0.05)
	end)
end
