-- MiniMapCard (#1200): the desktop and console minimap card under the Lune roblox fake. Zones,
-- named zones, the objective and the kite move on Frames built once, never per draw.
-- Changed expectations (#1562, Persia: "what am i even looking at here bro"): the card no longer
-- draws thermals or chests (fewer markers), and your zone is ringed in chalk on the deep sky
-- sheet instead of accent on paper. Zone names are white with a thin ink outline.
local roblox = require("@lune/roblox")
local MiniMap = require("../templates/simulator/src/shared/MiniMap")
local MiniMapCard = require("../templates/simulator/src/client/ui/MiniMapCard")
local Theme = require("../templates/simulator/src/shared/Theme")

local function view(o: any?): any
	return {
		heading = 30,
		zones = {
			{ u = 0.5, v = 0.5, w = 0.3, here = true, name = "Meadow" },
			{ u = 0.9, v = 0.5, w = 0.3, here = false, name = "Storm Peak" },
		},
		thermals = { { u = 0.2, v = 0.3 }, { u = 0.7, v = 0.8 } },
		chests = { { u = 0.4, v = 0.6, ready = true }, { u = 0.6, v = 0.4, ready = false } },
		objective = o,
	}
end

return function(t)
	local pulses = 0
	local motion = {
		scale = function(_, preset: string)
			pulses += if preset == "pulse" then 1 else 0
		end,
	}
	local deps = { rbx = roblox, theme = Theme, motion = motion, text = MiniMap.TEXT }
	local card = MiniMapCard.new(deps)
	local function shown(colour: string): { any }
		local out, hex = {}, roblox.Color3.fromHex(colour)
		for _, d in card.frame:GetDescendants() do
			local on = d:IsA("Frame")
				and d.Visible
				and (not d.Parent:IsA("Frame") or d.Parent.Visible)
			if on and d.BackgroundColor3 == hex then
				table.insert(out, d)
			end
		end
		return out
	end
	local K = Theme.base

	t.test("named zones and the kite show as the view says; no thermals or chests", function()
		card.draw(view())
		local zones = shown(K.sky)
		t.expect(#zones == 2, `two zone pads and no thermals, got {#zones}`)
		local here = 0
		for _, z in zones do
			local ring = z:FindFirstChildOfClass("UIStroke")
			here += if ring and ring.Color == roblox.Color3.fromHex(K.chalk) then 1 else 0
		end
		t.expect(here == 1, "only your zone is ringed in chalk")
		t.expect(#shown(K.premium) == 0, "no chest marks on the card")
		local turned, north, name = false, false, nil
		for _, d in card.frame:GetDescendants() do
			turned = turned or (d:IsA("Frame") and d.Rotation == 30)
			north = north or (d:IsA("TextLabel") and d.Text == MiniMap.TEXT.north)
			name = if d:IsA("TextLabel") and d.Text == "Storm Peak" then d else name
		end
		t.expect(name and name.TextColor3 == roblox.Color3.fromHex(K.chalk), "white zone names")
		local ink = name:FindFirstChildOfClass("UIStroke")
		t.expect(ink and ink.Thickness == MiniMapCard.INK, "a thin ink outline, not thick black")
		t.expect(turned and north, "the kite turns to the heading; N on the tab")
	end)

	t.test("the objective shows with its distance and pulses only when it changes", function()
		local before = #card.frame:GetDescendants()
		card.draw(view({ id = "c", u = 0.92, v = 0.5, text = MiniMap.distance(1234) }))
		card.draw(view({ id = "c", u = 0.9, v = 0.5, text = MiniMap.distance(1200) }))
		t.expect(pulses == 1, `one pulse for one new objective, got {pulses}`)
		local label
		for _, d in card.frame:GetDescendants() do
			label = if d:IsA("TextLabel") and d.Text == "1.2K studs" then d else label
		end
		t.expect(label and label.Parent.Visible, "the distance chip reads the latest text")
		t.expect(#card.frame:GetDescendants() == before, "draws reuse every Frame")
		card.draw(view(nil))
		t.expect(not label.Parent.Visible, "no objective, no chip")
		card.draw(view({ id = "d", u = 0.5, v = 0.1, text = "x" }))
		t.expect(pulses == 2, "a new objective pulses again")
	end)
end
