-- HatchStage (#1140): the hatch reveal's paper stage under the Lune roblox fake: a skip scrim
-- with a 44 pt Skip, the two-tint sunburst, the rare-only glow, the whole egg on every paint.
local roblox = require("@lune/roblox")
local HatchStage = require("../templates/simulator/src/client/ui/HatchStage")
local Theme = require("../templates/simulator/src/shared/Theme")

local function stage()
	local layer = roblox.Instance.new("ScreenGui")
	local placed = nil
	local function place(gui)
		placed = gui
	end
	local s = HatchStage.new({
		rbx = roblox,
		theme = Theme,
		layer = layer,
		place = place,
		skipText = "Skip",
	})
	return s, placed
end

return function(t)
	t.test("a hidden scrim button holds the stage, placed by its slot", function()
		local s, placed = stage()
		t.expect(s.root.ClassName == "TextButton" and not s.root.Visible, "hidden until a hatch")
		t.expect(placed == s.root, "Fit places the scrim")
		t.expect(s.skip.Text == "Skip" and s.skip.Size.Y.Offset >= 44, "44 pt Skip")
		t.expect(#s.burst:GetChildren() == HatchStage.RAYS, "one frame a ray")
	end)

	t.test("paint tints the rays in two tones, glows only rare tiers, mends the egg", function()
		local s = stage()
		s.top.Position = roblox.UDim2.fromScale(0.5, -2)
		s.paint({ hex = "#f5c542", word = "Legendary", name = "Gale Moth", rare = true })
		local rays = s.burst:GetChildren()
		t.expect(rays[1].BackgroundColor3 ~= rays[2].BackgroundColor3, "two tints")
		t.expect(s.glow.Visible and s.word.Text == "Legendary", "rare glow and the word")
		t.expect(s.top.Position == roblox.UDim2.fromScale(0.5, 0.25), "the shell is whole again")
		t.expect(s.egg.Visible and not s.art.Visible and not s.grid.Visible, "egg first")
		s.paint({ hex = "#3fbf5a", word = "Common", name = "Puff Sprite" })
		s.initial("Puff Sprite", "#3fbf5a")
		t.expect(not s.glow.Visible and s.glyph.Text == "P", "no common glow; the initial")
	end)
end
