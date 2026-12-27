-- The Patchwork raid's party chips (#1189) under the Lune roblox fake.
local roblox = require("@lune/roblox")
local Hud = require("../templates/simulator/src/shared/RaidHud")
local RaidParty = require("../templates/simulator/src/client/ui/RaidParty")
local Theme = require("../templates/simulator/src/shared/Theme")

local function mount()
	local strip = roblox.Instance.new("Frame")
	local d = { rbx = roblox, Theme = Theme, tokens = Theme.base, Hud = Hud, phone = true }
	return RaidParty.mount(d, strip), strip
end

local TOP = {
	{ name = "ana", taps = 40 },
	{ name = "bo", taps = 31 },
	{ name = "cy", taps = 12 },
	{ name = "di", taps = 9 },
}

return function(t)
	t.test("four pooled chips, hidden until the party has rows", function()
		local party, strip = mount()
		local built = #strip:GetDescendants()
		party.set({ phase = "on" })
		t.expect(not strip.Chip1.Visible and not strip.Chip4.Visible, "nobody has hit yet")
		party.set({ party = TOP, me = { rank = 2, taps = 31 } })
		party.set({ party = TOP, me = { rank = 2, taps = 31 } })
		t.expect(#strip:GetDescendants() == built, "a sync builds nothing")
		t.expect(strip.Chip1.TextLabel.Text == "#1 ana · 40" and strip.Chip4.Visible)
		t.expect(strip.Chip1.TextLabel.TextSize >= 14 and not strip.Chip1.TextLabel.TextScaled)
	end)

	t.test("your chip is sky blue with a bold edge; below the top three it is the last", function()
		local party, strip = mount()
		party.set({ party = TOP, me = { rank = 2, taps = 31 } })
		local mine = strip.Chip2
		t.expect(mine.TextLabel.Text == `#2 {Hud.TEXT.you} · 31`)
		t.expect(mine.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.sky))
		t.expect(mine.UIStroke.Thickness == Theme.stroke.regular)
		t.expect(strip.Chip1.UIStroke.Thickness == Theme.stroke.hairline, "the others' hairline")
		party.set({ party = TOP, me = { rank = 11, taps = 2 } })
		t.expect(strip.Chip4.TextLabel.Text == `#11 {Hud.TEXT.you} · 2`)
		t.expect(strip.Chip2.TextLabel.Text == "#2 bo · 31", "back to bo")
		t.expect(strip.Chip2.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.kraft))
	end)
end
