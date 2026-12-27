-- MiniMapCard (#1200, readable redo for #1562) under the Lune roblox fake: named zone pads, your
-- arrow, the goal with its guide line and named chip, all on Frames built once, never per draw.
-- Changed expectations (#1562, Persia: "what am i even looking at here bro"): the card no longer
-- draws thermals or chests (fewer markers), your zone is ringed in chalk on the deep sky sheet
-- instead of accent on paper, and the chip names the goal as well as its distance.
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
		thermals = { { u = 0.2, v = 0.3 } }, -- the shared view still has them; the card ignores them
		chests = { { u = 0.4, v = 0.6, ready = true } },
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
	local K = Theme.base
	local function visible(d: any): boolean
		while d and d ~= card.frame do
			if d:IsA("GuiObject") and not d.Visible then
				return false
			end
			d = d.Parent
		end
		return true
	end
	local function shown(colour: string): { any }
		local out, hex = {}, roblox.Color3.fromHex(colour)
		for _, d in card.frame:GetDescendants() do
			if d:IsA("Frame") and visible(d) and d.BackgroundColor3 == hex then
				table.insert(out, d)
			end
		end
		return out
	end
	local function text(s: string): any
		for _, d in card.frame:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == s and visible(d) then
				return d
			end
		end
		return nil
	end

	t.test("zones are named, yours ringed in chalk; no thermal or chest marks", function()
		card.draw(view())
		local pads = shown(K.sky)
		t.expect(#pads == 2, `two zone pads and nothing else sky, got {#pads}`)
		local ringed = 0
		for _, p in pads do
			local ring = p:FindFirstChildOfClass("UIStroke")
			ringed += if ring.Color == roblox.Color3.fromHex(K.chalk) then 1 else 0
		end
		t.expect(ringed == 1, "only your zone is ringed in chalk")
		t.expect(#shown(K.premium) == 0, "no chest marks on the card")
		local name = text("Storm Peak")
		t.expect(name ~= nil, "each pad shows its zone's name")
		t.expect(name.TextColor3 == roblox.Color3.fromHex(K.chalk), "white names")
		local ink = name:FindFirstChildOfClass("UIStroke")
		t.expect(ink and ink.Thickness == MiniMapCard.INK, "a thin ink outline, not thick black")
		t.expect(text(MiniMap.TEXT.north) ~= nil, "N on the tab")
	end)

	t.test("your arrow turns to the heading: two chalk bars meeting at the nose", function()
		card.draw(view())
		local bars, arrow = 0, nil
		for _, d in shown(K.chalk) do
			if d.Rotation == 32 or d.Rotation == -32 then
				bars += 1
				arrow = d.Parent
			end
		end
		t.expect(bars == 2 and arrow.Rotation == 30, "a chevron turned to 30 degrees")
	end)

	t.test("the goal is marked, lined to you and named on the chip; pulses on change", function()
		local before = #card.frame:GetDescendants()
		card.draw(
			view({ id = "peak", u = 0.92, v = 0.5, text = "1.2K studs", name = "Storm Peak" })
		)
		card.draw(view({ id = "peak", u = 0.5, v = 0.1, text = "1K studs", name = "Storm Peak" }))
		t.expect(pulses == 1, `one pulse for one new objective, got {pulses}`)
		local chip = text(string.format(MiniMap.TEXT.goal, "Storm Peak", "1K studs"))
		t.expect(chip ~= nil, "the chip names the goal and its distance")
		local accents = shown(K.accent)
		t.expect(#accents == 3, `diamond, guide line and chip, got {#accents}`)
		local line
		for _, d in accents do
			line = if d.Rotation == 0 and d.Size.Y.Scale > 0.3 then d else line
		end
		t.expect(line and math.abs(line.Size.Y.Scale - 0.4) < 1e-6, "the line reaches the goal")
		t.expect(#card.frame:GetDescendants() == before, "draws reuse every Frame")
		card.draw(view(nil))
		t.expect(#shown(K.accent) == 0, "no objective, no goal, line or chip")
		card.draw(view({ id = "cove", u = 0.5, v = 0.1, text = "x" }))
		t.expect(pulses == 2 and text("x") ~= nil, "a new objective pulses; unnamed shows distance")
	end)
end
