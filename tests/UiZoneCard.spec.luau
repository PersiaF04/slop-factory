-- The sky-zone card (#1142): placed through Slots.zoneCard on the Transition layer, it sweeps
-- in, lands, holds and sweeps out; reduced motion snaps the sweeps but still holds the card.
local roblox = require("@lune/roblox")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")
local ZoneCard = require("../templates/simulator/src/client/ui/ZoneCard")

local function rig(snap: boolean, phone: boolean)
	local log = { tweens = {}, waits = {}, landed = 0, done = 0 }
	local layer = roblox.Instance.new("ScreenGui")
	local card = ZoneCard.new({
		motion = {
			tween = function(inst, _, goal)
				if snap then
					inst.Position = goal.Position
					return nil
				end
				local tw: any = { Completed = {} }
				function tw.Completed.Once(_, fn)
					tw.finish = function()
						inst.Position = goal.Position
						fn()
					end
				end
				table.insert(log.tweens, tw)
				return tw
			end,
		},
		layer = layer,
		place = function(gui) -- Fit.apply, with Lune's UDim2
			gui.Size = roblox.UDim2.fromScale(Slots.zoneCard.size[1], Slots.zoneCard.size[2])
		end,
		tokens = Theme,
		phone = function()
			return phone
		end,
		delay = function(_, fn)
			table.insert(log.waits, fn)
		end,
		rbx = roblox,
	})
	local function show()
		card.show("Spaghetti Reef", "12,000 ft", function()
			log.landed += 1
		end, function()
			log.done += 1
		end)
	end
	return card, log, layer, show
end

return function(t)
	t.test("sweeps in from the left, lands, holds, then sweeps out to the right", function()
		local card, log, layer, show = rig(false, true)
		t.expect(card.card.Parent == layer and not card.card.Visible, "hidden on the layer")
		t.expect(math.abs(card.card.Size.Y.Scale - Slots.zoneCard.size[2]) < 1e-6, "slot")
		show()
		local title, sub = card.face:FindFirstChild("heading"), card.face:FindFirstChild("label")
		t.expect(title.Text == "Spaghetti Reef" and sub.Text == "12,000 ft", "the two lines")
		t.expect(title.TextSize == Theme.size("heading", true) and sub.TextSize >= 14, "phone")
		t.expect(not card.face.Active and not card.card.Active, "never tappable")
		t.expect(card.card.Visible and card.face.Position.X.Scale == -1 and log.landed == 0, "in")
		log.tweens[1].finish()
		t.expect(log.landed == 1 and card.face.Position.X.Scale == 0 and #log.waits == 1, "held")
		log.waits[1]()
		log.tweens[2].finish()
		t.expect(not card.card.Visible and card.face.Position.X.Scale == 1 and log.done == 1)
	end)

	t.test("reduced motion snaps the sweeps; the card still holds to be read", function()
		local card, log, _, show = rig(true, false)
		show()
		t.expect(card.face:FindFirstChild("heading").TextSize == Theme.size("heading", false))
		t.expect(card.card.Visible and log.landed == 1 and log.done == 0, "snapped in, holding")
		log.waits[1]()
		t.expect(not card.card.Visible and log.done == 1, "snapped out")
	end)
end
