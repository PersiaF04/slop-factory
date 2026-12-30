-- ZoneArrival (#1756): the first-arrival name card — its lines, hold and token ownership —
-- plus Rules.visitZone's once-per-zone-per-save marking behind the server's ZoneArrival fire.
local roblox = require("@lune/roblox")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")
local Rules = require("../templates/simulator/src/shared/Rules")
local ZoneArrival = require("../templates/simulator/src/client/ui/ZoneArrival")

local function rig(snap: boolean, phone: boolean)
	local log = { opens = 0, closes = 0, waits = {} }
	local layer = roblox.Instance.new("ScreenGui")
	local card = ZoneArrival.new({
		motion = {
			open = function()
				log.opens += 1
				return if snap then nil else {}
			end,
			close = function(_, done)
				log.closes += 1
				if done then
					done()
				end
			end,
		},
		layer = layer,
		place = function(gui) -- Fit.apply, with Lune's UDim2
			gui.Size = roblox.UDim2.fromScale(Slots.zoneArrival.size[1], Slots.zoneArrival.size[2])
		end,
		tokens = Theme,
		text = Rules.HUD_TEXT,
		phone = function()
			return phone
		end,
		delay = function(_, fn)
			table.insert(log.waits, fn)
		end,
		rbx = roblox,
	})
	return card, log, layer
end

return function(t)
	t.test("a first visit marks the save and never fires again", function()
		local data: any = {}
		t.expect(Rules.visitZone(data, "canopy"), "first arrival reports")
		t.expect(data.zoneVisits.canopy == true, "and persists")
		t.expect(not Rules.visitZone(data, "canopy"), "the same zone stays quiet")
		t.expect(Rules.visitZone(data, "moon"), "another zone still reports")
		local fresh: any = {}
		t.expect(fresh.zoneVisits == nil and Rules.visitZone(fresh, "cliffs"), "old saves too")
	end)

	t.test("shows the zone's name over the discovered line, holds, then closes", function()
		local card, log, layer = rig(false, true)
		t.expect(card.card.Parent == layer and not card.card.Visible, "hidden on the layer")
		t.expect(
			math.abs(card.card.Size.Y.Scale - Slots.zoneArrival.size[2]) < 1e-6,
			"the arrival slot"
		)
		card.show("Spaghetti Reef")
		local title, sub = card.face:FindFirstChild("heading"), card.face:FindFirstChild("label")
		t.expect(
			title.Text == "Spaghetti Reef" and sub.Text == Rules.HUD_TEXT.zoneArrival,
			"the two lines"
		)
		t.expect(
			title.TextSize == math.floor(Theme.size("heading", true) * ZoneArrival.ZOOM + 0.5)
				and sub.TextSize >= 14,
			"big but still phone-safe"
		)
		t.expect(card.card.Visible and log.opens == 1 and #log.waits == 1, "opened, holding")
		log.waits[1]()
		t.expect(log.closes == 1 and not card.card.Visible, "closed after the hold")
	end)

	t.test("a second arrival during the hold owns the card", function()
		local card, log = rig(true, false)
		card.show("Windy Cliffs")
		card.show("Storm Peak")
		t.expect(card.face:FindFirstChild("heading").Text == "Storm Peak", "the latest zone's name")
		log.waits[1]() -- the stale hold's timer: not the owner, closes nothing
		t.expect(card.card.Visible and log.closes == 0, "the first hold never closes the card")
		log.waits[2]()
		t.expect(not card.card.Visible and log.closes == 1, "the second hold closes it")
	end)
end
