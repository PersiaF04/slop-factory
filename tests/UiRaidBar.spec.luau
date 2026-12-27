-- The Patchwork raid's boss bar (#1189) under the Lune roblox fake, with motion gated.
local roblox = require("@lune/roblox")
local Hud = require("../templates/simulator/src/shared/RaidHud")
local Theme = require("../templates/simulator/src/shared/Theme")
local hex = roblox.Color3.fromHex

return function(t)
	t.test("health, phase tint, seams, clock, a rebuild-free sync, 14 pt text", function()
		local motion = require("../templates/simulator/src/client/ui/Motion").new({
			TweenInfo = { new = function() end },
			Enum = roblox.Enum,
			Instance = roblox.Instance,
			Spring = require("../packages/framework/src/Spring"),
			reducedMotion = function()
				return true
			end,
		} :: any)
		local d: any =
			{ rbx = roblox, Theme = Theme, tokens = Theme.base, Hud = Hud, motion = motion }
		d.Fit, d.slot, d.layer, d.phone =
			{ apply = function() end }, {}, roblox.Instance.new("Frame"), true
		local bar = require("../templates/simulator/src/client/ui/RaidBar").mount(d)
		local root, by = d.layer.RaidBar, {}
		bar.set({ phase = "on", left = 90, shields = 3, total = 6 })
		local count = #root:GetDescendants()
		bar.set({ phase = "on", left = 90, shields = 3, total = 6 })
		t.expect(#root:GetDescendants() == count and root.Visible, "shown; a sync builds nothing")
		for _, g in root:GetDescendants() do
			if g:IsA("GuiObject") then
				by[g.ZIndex] = (by[g.ZIndex] or 0) + 1
				by[g.ZIndex .. (if g:IsA("TextLabel") then g.Text else "")] = g
				t.expect(not g:IsA("TextLabel") or g.TextSize >= 14 and not g.TextScaled)
			end
		end
		t.expect(math.abs(by["3"].Size.X.Scale - 0.5) < 1e-6, "half the shields up")
		t.expect(by["3"].BackgroundColor3 == hex(Theme.base.accent), "phase 2")
		t.expect(by[4] == Hud.PHASES - 1 and by["63/6"] and by["5"].BackgroundTransparency == 1)
		local clock = by["11:30"]
		bar.clock(12)
		t.expect(clock.Text == "0:12" and clock.Parent.BackgroundColor3 == hex(Theme.base.close))
		bar.set({ phase = "on", left = 50, shields = 0, total = 6, result = "won" })
		t.expect(not root.Visible and bar.party.Parent, "hidden with a result; the party strip")
	end)
end
