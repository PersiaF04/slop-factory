-- CompassStrip (#1200): the touch-screen compass tape under the Lune roblox fake. Ticks, letters,
-- thermal dots, chest tabs and the objective move on Frames built once, never per draw.
local roblox = require("@lune/roblox")
local CompassStrip = require("../templates/simulator/src/client/ui/CompassStrip")
local MiniMap = require("../templates/simulator/src/shared/MiniMap")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	local pulses = 0
	local motion = {
		scale = function(_, preset: string)
			pulses += if preset == "pulse" then 1 else 0
		end,
	}
	local strip = CompassStrip.new({ rbx = roblox, theme = Theme, motion = motion, phone = true })
	local function view(o: any?): any
		local chests = { { t = 0.3, ready = true }, { t = 0.6, ready = false } }
		return {
			ticks = MiniMap.ticks(0, MiniMap.FOV),
			thermals = { 0.4 },
			chests = chests,
			objective = o,
		}
	end
	local function visible(pred: (any) -> boolean): { any }
		local out = {}
		for _, d in strip.frame:GetDescendants() do
			local up = if d:IsA("GuiObject") then d else nil
			while up and up ~= strip.frame and up.Visible do
				up = up.Parent
			end
			if up == strip.frame and pred(d) then
				table.insert(out, d)
			end
		end
		return out
	end
	local function colour(hex: string): (any) -> boolean
		return function(d)
			return d:IsA("Frame") and d.BackgroundColor3 == roblox.Color3.fromHex(hex)
		end
	end
	local K = Theme.base

	t.test("facing north: N mid-tape, bars either side, E and W out of view", function()
		strip.draw(view())
		local letters = visible(function(d)
			return d:IsA("TextLabel") and d.Text ~= ""
		end)
		t.expect(#letters == 1 and letters[1].Text == MiniMap.TEXT.north, "only N in 150 degrees")
		t.expect(letters[1].Position.X.Scale == 0.5, "N under the notch")
		t.expect(#visible(colour(K.ink)) >= 10, "ten plain bars")
	end)

	t.test("thermals and chests ride the tape; a cooling chest is faded", function()
		strip.draw(view())
		t.expect(#visible(colour(K.sky)) == 1, "one thermal dot")
		t.expect(#visible(colour(K.premium)) == 1, "one ready chest")
		t.expect(#visible(colour(Theme.mix(K.premium, K.paper, 0.6))) == 1, "one cooling")
	end)

	t.test("the objective shows its distance and pulses only when it changes", function()
		local before = #strip.frame:GetDescendants()
		strip.draw(view({ id = "c", t = 1, text = MiniMap.distance(1234) }))
		strip.draw(view({ id = "c", t = 0.9, text = MiniMap.distance(1200) }))
		t.expect(pulses == 1, `one pulse for one new objective, got {pulses}`)
		local chip = visible(function(d)
			return d:IsA("TextLabel") and d.Text == "1.2K studs"
		end)
		t.expect(#chip == 1 and chip[1].Parent.Visible, "the chip reads the latest distance")
		t.expect(#strip.frame:GetDescendants() == before, "draws reuse every Frame")
		strip.draw(view(nil))
		t.expect(not chip[1].Parent.Visible, "no objective, no chip")
	end)
end
