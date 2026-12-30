-- HatchStage (#1140): the hatch reveal's minimal stage under the Lune roblox fake: a light dim,
-- the critter large and centre, rarity and name beneath, and a centred 44 pt Skip/Nice button.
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
		t.expect(s.skip.AnchorPoint.X == 0.5 and s.skip.Position.X.Scale == 0.5, "centred")
		t.expect(s.skip.Parent == s.stage and s.skip.Position.Y.Scale > 0.9, "beneath the critter")
		t.expect(s.root.BackgroundTransparency >= 0.5, "only a light dim")
		t.expect(s.art.Size.X.Scale >= 0.6 and s.art.BackgroundTransparency == 1, "large bare art")
	end)

	t.test("paint keeps the rarity and name under the critter and mends the egg", function()
		local s = stage()
		s.top.Position = roblox.UDim2.fromScale(0.5, -2)
		s.paint({ hex = "#f5c542", word = "Legendary", name = "Gale Moth", rare = true })
		t.expect(s.word.Text == "Legendary" and s.name.Text == "Gale Moth", "rarity and name")
		t.expect(s.word.TextColor3 == roblox.Color3.fromHex("#f5c542"), "rarity tint")
		t.expect(s.art.Position.Y.Scale < s.word.Position.Y.Scale, "rarity under the critter")
		t.expect(s.word.Position.Y.Scale < s.name.Position.Y.Scale, "name under the rarity")
		t.expect(s.top.Position == roblox.UDim2.fromScale(0.5, 0.25), "the shell is whole again")
		t.expect(s.egg.Visible and not s.art.Visible and not s.grid.Visible, "egg first")
		s.paint({ hex = "#3fbf5a", word = "Common", name = "Puff Sprite" })
		s.initial("Puff Sprite", "#3fbf5a")
		t.expect(s.glyph.Text == "P" and s.glyph.BackgroundTransparency == 1, "bare initial")
	end)
end
