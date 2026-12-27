-- CritterPlate (#1192): one paper nameplate: tag, rarity ribbon and word, level seal, knot, and
-- a distance fade that keeps see-through parts see-through. Runs under the Lune roblox fake.
local roblox = require("@lune/roblox")
local CritterPlate = require("../templates/simulator/src/client/ui/CritterPlate")
local CritterPlates = require("../templates/simulator/src/shared/CritterPlates")
local Theme = require("../templates/simulator/src/shared/Theme")

local function plate(phone: boolean?)
	return CritterPlate.new({
		rbx = roblox,
		theme = Theme,
		phone = phone,
		levelText = CritterPlates.TEXT.level,
		far = CritterPlates.TUNING.far,
	})
end

return function(t)
	t.test("a paper tag on a knot, culled at the fade's far edge", function()
		local p = plate()
		local gui = p.gui
		t.expect(gui.ClassName == "BillboardGui" and gui.MaxDistance == CritterPlates.TUNING.far)
		t.expect(gui.LightInfluence == 0 and not gui.AlwaysOnTop, "unlit, behind walls")
		local tag = gui.Tag
		t.expect(tag.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.paper), "cream paper")
		t.expect(tag.Rotation == CritterPlate.TILT and tag:FindFirstChildOfClass("UIStroke"))
		t.expect(gui.Knot.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.kraft))
	end)

	t.test("show dresses name, rarity word, ribbon and level seal", function()
		local p = plate()
		p.show({ name = "Gale Moth", word = "Rare", hex = "#2457a6", level = 3 })
		local tag = p.gui.Tag
		t.expect(tag.Title.Text == "Gale Moth" and tag.Rarity.Text == "Rare")
		t.expect(tag.Level.Text.Text == "Lv 3", "the server's level")
		local rare = roblox.Color3.fromHex("#2457a6")
		t.expect(tag.Ribbon.BackgroundColor3 == rare and tag.Level.BackgroundColor3 == rare)
		t.expect(
			tag.Level.Text.TextColor3 == roblox.Color3.fromHex(Theme.base.chalk),
			"chalk on deep"
		)
		p.show({ name = "Puff", word = "Common", hex = "#fff3d6", level = 1 })
		t.expect(tag.Level.Text.TextColor3 == roblox.Color3.fromHex(Theme.base.ink), "re-dressed")
	end)

	t.test("phone text never drops below 14", function()
		local tag = plate(true).gui.Tag
		for _, label in { tag.Title, tag.Rarity, tag.Level.Text } do
			t.expect(label.TextSize >= 14, label.Name)
		end
	end)

	t.test("fade turns every drawn part down together and disables when gone", function()
		local p = plate()
		p.fade(0.5)
		t.expect(
			p.gui.Tag.BackgroundTransparency == 0.5 and p.gui.Tag.Title.TextTransparency == 0.5
		)
		t.expect(p.gui.Tag.UIStroke.Transparency == 0.5 and p.gui.Enabled)
		t.expect(p.gui.Tag.Title.BackgroundTransparency == 1, "label boxes stay clear")
		p.fade(1)
		t.expect(not p.gui.Enabled, "a gone plate costs no draw")
		p.fade(0)
		t.expect(p.gui.Enabled and p.gui.Knot.BackgroundTransparency == 0)
	end)
end
