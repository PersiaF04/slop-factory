-- ComboChit (#1203): the combo meter's paper art under the Lune roblox fake: built hidden with
-- fixed phone text, painted with the multiplier and heat, and put back on its pin.
local roblox = require("@lune/roblox")
local Chit = require("../templates/simulator/src/client/ui/ComboChit")
local ComboMeter = require("../templates/simulator/src/shared/ComboMeter")
local Theme = require("../templates/simulator/src/shared/Theme")
local Rules = require("../templates/simulator/src/shared/Rules")

local function art(tokens: any?)
	return Chit.new({ rbx = roblox }, {
		theme = Theme,
		rules = ComboMeter,
		max = Rules.COMBO.max,
		phone = true,
		tokens = tokens,
	})
end

return function(t)
	t.test("built hidden: the word and a disc, fixed phone text of 14 and up", function()
		local a = art()
		t.expect(a.root.Name == "ComboMeter" and not a.root.Visible, "hidden until a streak")
		local seen = {}
		for _, d in a.root:GetDescendants() do
			if d:IsA("TextLabel") then
				seen[d.Text] = true
				t.expect(not d.TextScaled and d.TextSize >= 14, "fixed text, 14 and up")
			end
		end
		t.expect(seen[ComboMeter.TEXT.label], "the word comes from the string table")
		t.expect(a.disc.Parent == a.chit and a.chit.Rotation == Chit.REST, "pinned crooked")
	end)

	t.test("paint: the multiplier and the heat, an event's tokens too", function()
		local a = art()
		a.paint(9)
		t.expect(a.times.Text == "x9", "the multiplier")
		local want = ComboMeter.heat(Theme.base, 9, Rules.COMBO.max)
		t.expect(a.disc.BackgroundColor3 == roblox.Color3.fromHex(want), "the heat")
		local event = Theme.event(Theme.base, "#ff6fae")
		local e = art(event)
		e.paint(Rules.COMBO.max)
		t.expect(e.disc.BackgroundColor3 == roblox.Color3.fromHex(event.premium), "gold at cap")
	end)

	t.test("pose puts a tipped, punched chit back on its pin", function()
		local a = art()
		local scale = roblox.Instance.new("UIScale")
		scale.Name, scale.Scale, scale.Parent = "MotionScale", 1.3, a.disc
		a.chit.Rotation, a.chit.Position = 30, roblox.UDim2.fromScale(0, 0)
		a.pose()
		t.expect(a.chit.Rotation == Chit.REST and a.chit.Position == a.home, "on its pin")
		t.expect(scale.Scale == 1, "full size")
	end)
end
