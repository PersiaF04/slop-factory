-- PerkKite (#1179): one perk's paper kite, under the Lune roblox fake. A touch-sized hit box,
-- its name under it, and a face that reads locked, open, affordable or maxed.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local PerkKite = require("../templates/simulator/src/client/ui/PerkKite")
local PerkTree = require("../templates/simulator/src/shared/PerkTree")
local Theme = require("../templates/simulator/src/shared/Theme")

-- A fake motion (on or gated) and FxPool: pulses, tweens and leases are counted.
local function rig(on: boolean)
	local seen = { pulses = 0, tweens = 0, live = 0 }
	local motion = {
		enabled = function()
			return on
		end,
		scale = function()
			seen.pulses += 1
		end,
		tween = function() -- nil: the chip settles at once
			seen.tweens += 1
		end,
	}
	local fx = {
		lease = function()
			seen.live += 1
			return roblox.Instance.new("ImageLabel")
		end,
		release = function(chip)
			seen.live -= 1
			assert(chip.Rotation == 0, "a chip goes back unrotated")
		end,
	}
	return { rbx = roblox, theme = Theme, phone = true, motion = motion, fx = fx }, seen
end
local env = rig(true)
local tailwind = PerkTree.node(Config, "tailwind")

return function(t)
	t.test("a touch-sized hit box with the perk's name under its diamond", function()
		local kite = PerkKite.new(env, tailwind, 120)
		t.expect(kite.hit.Size.X.Offset >= 44 and kite.hit.Size.Y.Offset >= 44, "44 pt target")
		t.expect(kite.hit.Label.Text == "Tailwind" and kite.visual.Rotation == 45, "a diamond")
		t.expect(kite.hit.Label.TextSize >= 14 and not kite.hit.Label.TextScaled, "14 on a phone")
	end)

	t.test("the face says locked, open, affordable or maxed, and the level in words", function()
		local kite = PerkKite.new(env, tailwind, 120)
		local function paint(levels, gems, selected)
			local data = { perkTree = levels }
			kite.paint(PerkTree.detail(Config, data, tailwind, gems), selected)
			return "#" .. kite.visual.BackgroundColor3:ToHex():lower()
		end
		t.expect(paint({}, 99) == Theme.base.kraft and kite.visual.BackgroundTransparency > 0)
		t.expect(paint({ gust = 1 }, 0) == Theme.base.paper, "open, short of Gems")
		t.expect(paint({ gust = 1 }, 30) == Theme.base.accent, "30 Gems buys it: the accent")
		t.expect(paint({ gust = 1, tailwind = 5 }, 0) == Theme.base.premium, "maxed reads gold")
		t.expect(kite.hit.Level.Text == "5/5", kite.hit.Level.Text)
		local stroke = kite.visual:FindFirstChildOfClass("UIStroke")
		t.expect(stroke.Thickness == Theme.stroke.regular, "not selected")
		paint({}, 0, true)
		t.expect(stroke.Thickness == Theme.stroke.bold, "the selected kite's bold outline")
	end)

	t.test("a granted level bursts pooled chips, none when gated", function()
		local on, seen = rig(true)
		PerkKite.new(on, tailwind, 120).burst()
		t.expect(seen.pulses == 1 and seen.tweens == PerkKite.CHIPS, `{seen.tweens} chips`)
		t.expect(seen.live == 0, "every chip is back in the pool")
		local gated, quiet = rig(false)
		PerkKite.new(gated, tailwind, 120).burst()
		t.expect(quiet.tweens == 0 and quiet.live == 0, "no chips under reduced motion")
	end)
end
