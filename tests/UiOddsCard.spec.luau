-- OddsCard (#1208): a paid egg's paper odds card under the Lune roblox fake, motion gated.
local roblox = require("@lune/roblox")
local Odds = require("../packages/framework/src/Odds")
local OddsBoard = require("../templates/simulator/src/shared/OddsBoard")
local Theme = require("../templates/simulator/src/shared/Theme")
local Config = require("../templates/simulator/src/shared/Config")

local function card(phone: boolean?): any
	local motion = require("../templates/simulator/src/client/ui/Motion").new({
		Enum = roblox.Enum,
		TweenInfo = { new = function() end },
		reducedMotion = function()
			return true
		end,
	} :: any)
	local tint = function()
		return Theme.base.buy
	end
	local d = {
		rbx = roblox,
		Theme = Theme,
		Text = OddsBoard.TEXT,
		motion = motion,
		tint = tint,
		phone = phone,
	}
	return require("../templates/simulator/src/client/ui/OddsCard").new(d)
end

local function egg(odds: { number }): any
	local critters = {}
	for i, n in odds do
		table.insert(critters, { name = `C{i}`, odds = n, secret = n < 1 })
	end
	return OddsBoard.event(Odds, Config, { name = "Test Egg", critters = critters }, "None")
end

return function(t)
	t.test("rows carry the tag, the exact percent and a fill snapped to its share", function()
		local c = card(true)
		c.set(egg({ 60, 39.9, 0.1 }), "odds", 1)
		local r1, r3 = c.root.Row1, c.root.Row3
		t.expect(r1.Tag.Word.Text == "C1" and r1.Percent.Text == "60.00%", "row 1")
		t.expect(r3.Percent.Text == "0.10%", "the secret's odds are disclosed too")
		t.expect(r1.Track.Fill.Size.X.Scale == 1, "likeliest row fills its track")
		t.expect(math.abs(r3.Track.Fill.Size.X.Scale - OddsBoard.MIN_FILL) < 1e-6, "a sliver")
		t.expect(r3.Tag.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.ink), "secret: ink")
		t.expect(c.root.Title.TextLabel.Text == "Test Egg odds", "title")
		t.expect(not c.root.Title.Luck.Visible and not c.root.Direct.Visible, "no chip, no note")
		for _, g in c.root:GetDescendants() do
			t.expect(not g:IsA("TextLabel") or g.TextSize >= 14 and not g.TextScaled, "14 pt")
		end
	end)

	t.test("a refresh reuses pooled rows; restricted modes note or hide", function()
		local c = card()
		c.set(egg({ 60, 39.9, 0.1 }), "odds", 1)
		local count = #c.root:GetDescendants()
		c.set(egg({ 50, 50 }), "direct", 2)
		t.expect(#c.root:GetDescendants() == count, "a refresh builds nothing")
		t.expect(not c.root.Row3.Visible and c.root.Row2.Visible, "the third row hides")
		t.expect(c.root.Title.Luck.TextLabel.Text == "Luck ×2" and c.root.Title.Luck.Visible)
		t.expect(c.root.Visible and c.root.Direct.Visible, "the gold direct-buy note")
		c.set(egg({ 100 }), "hidden", 1)
		t.expect(not c.root.Visible, "hidden")
	end)
end
