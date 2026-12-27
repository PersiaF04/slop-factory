-- OddsShelf (#1208): the shop's zone and event odds cards under the Lune roblox fake.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local isPaid = require("../templates/simulator/src/shared/Rules").isPaid

local function shelf(): (any, any, any)
	local parent = roblox.Instance.new("Frame")
	local s = require("../templates/simulator/src/client/ui/OddsShelf").mount({
		rbx = roblox,
		Theme = require("../templates/simulator/src/shared/Theme"),
		motion = {
			tween = function(inst: any, _, goal: any) -- reduced motion: snap
				inst.Size = goal.Size
			end,
		},
		Odds = require("../packages/framework/src/Odds"),
		OddsBoard = require("../templates/simulator/src/shared/OddsBoard"),
		config = Config,
		colour = require("../packages/framework/src/RewardFx").rarityColour,
		parent = parent,
	})
	local zone, event = table.unpack(parent:GetChildren())
	if zone.LayoutOrder > event.LayoutOrder then
		zone, event = event, zone
	end
	return s, zone, event
end

return function(t)
	t.test("zone card first with its pity foot; the event card only while it runs", function()
		local s, zone, event = shelf()
		t.expect(s.owns(zone) and s.owns(event), "both cards are the shelf's")
		local feet = { zone = "Next pity", event = "Every 25th" }
		s.refresh(Config.zones[1].id, 1, { restricted = false, eventOn = false, feet = feet })
		t.expect(zone.Visible and zone.Foot.Text == "Next pity" and not event.Visible, "off")
		s.refresh(Config.zones[1].id, 1, { restricted = false, eventOn = true, feet = feet })
		t.expect(event.Visible and event.Foot.Text == "Every 25th", "event card")
		t.expect(event.Title.TextLabel.Text == `{Config.event.egg.name} odds`, "its title")
	end)

	t.test("restricted: the zone egg swaps to direct buys, a paid event egg hides", function()
		local s, zone, event = shelf()
		s.refresh(Config.zones[1].id, 1, { restricted = true, eventOn = true, feet = {} })
		t.expect(zone.Visible and zone.Direct.Visible == isPaid(Config, Config.egg.currency))
		t.expect(event.Visible == not isPaid(Config, Config.event.currency), "event egg")
	end)
end
