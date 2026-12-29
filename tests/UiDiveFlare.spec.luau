-- Kite Dive's Open kite button (#1167): a 44 pt touch target at Slots.diveFlare, keyboard and
-- pad keys bound only while armed, one flare intent a dive from either, and one pulse as the
-- kite enters the Perfect band.
local DiveFlare = require("../templates/simulator/src/client/ui/DiveFlare")
local DivePaper = require("../templates/simulator/src/client/ui/DivePaper")
local DiveScore = require("../templates/simulator/src/shared/DiveScore")
local FakeUi = require("./FakeUi")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox")
local Icons = require("../templates/simulator/src/shared/Icons")
local IconArt = require("../templates/simulator/src/client/ui/IconArt")

local function rig()
	local rbx, made, instance = FakeUi.world()
	local hud, w = instance("ScreenGui"), { flares = 0, pulses = 0, bound = {} }
	w.flare = DiveFlare.new({
		rbx = rbx,
		text = DiveScore.TEXT,
		Theme = Theme,
		phone = function()
			return true
		end,
		slots = Slots,
		fit = function(node, slot)
			node.slot = slot
		end,
		layer = function(name)
			assert(name == "Game", "the dive controls live on the Game layer (#1922)")
			return hud
		end,
		motion = {
			press = function() end,
			scale = function(_, preset)
				w.pulses += if preset == "pulse" then 1 else 0
			end,
			enabled = function()
				return true
			end,
			tween = function(_, name)
				w.wobbled = name == "pulse"
			end,
		},
		Actions = {
			bind = function(_, name, spec, fn)
				w.bound[name] = { spec = spec, fn = fn }
			end,
			unbind = function(_, name)
				w.bound[name] = nil
			end,
		},
		cas = {},
		Paper = DivePaper,
		iconArt = IconArt,
		icons = Icons,
		flare = function()
			w.flares += 1
		end,
		cue = function() end,
	})
	w.button, w.made = hud:FindFirstChild("DiveFlare"), made
	return w
end

return function(t)
	t.test("a 44 pt button at its slot; keys and pad bound only while armed", function()
		local w = rig()
		t.expect(w.button.slot == Slots.diveFlare and w.button.Text == "Open kite", "placed")
		local floor = FakeUi.all(w.made, "UISizeConstraint")[1]
		t.expect(floor.MinSize.X >= 44 and floor.MinSize.Y >= 44, "44 pt")
		t.expect(not w.button.Visible and w.bound.DiveFlare == nil, "unarmed between dives")
		w.flare.arm()
		local keys = w.bound.DiveFlare
		t.expect(w.button.Visible and #keys.spec.keyboard > 0 and #keys.spec.gamepad > 0, "armed")
		t.expect(keys.spec.menu, "the button is the touch target, not a CAS one")
		w.flare.disarm()
		t.expect(not w.button.Visible and w.bound.DiveFlare == nil, "disarmed")
	end)

	t.test("the glide medallion pokes off the button's corner, capped in size (#1199)", function()
		local w = rig()
		local glide = w.button:FindFirstChild("Glide")
		t.expect(glide and glide.AnchorPoint == roblox.Vector2.new(0.3, 0.3), "on the corner")
		t.expect(glide.SizeConstraint == roblox.Enum.SizeConstraint.RelativeYY, "square off height")
		local cap = glide:FindFirstChildOfClass("UISizeConstraint")
		t.expect(cap and cap.MaxSize.X == DivePaper.BADGE, "never chunky on a tall portrait button")
		t.expect(glide.ZIndex == 3, "drawn over the label")
	end)

	t.test("the button or a key sends the flare once a dive", function()
		local w = rig()
		w.flare.arm()
		w.button.Activated:Fire()
		w.button.Activated:Fire()
		t.expect(w.flares == 1 and w.bound.DiveFlare == nil, "once, then unbound")
		w.flare.arm()
		w.bound.DiveFlare.fn(roblox.Enum.UserInputState.End)
		t.expect(w.flares == 1, "only on the press")
		w.bound.DiveFlare.fn(roblox.Enum.UserInputState.Begin)
		t.expect(w.flares == 2 and not w.button.Visible, "a key flares too")
	end)

	t.test("one pulse on entering the Perfect band, none unarmed", function()
		local w = rig()
		w.flare.cue(true)
		t.expect(w.pulses == 0, "unarmed")
		w.flare.arm()
		w.flare.cue(false)
		w.flare.cue(true)
		w.flare.cue(true)
		t.expect(w.pulses == 1 and w.wobbled, "once on the way in, the glide medallion wobbling")
		w.flare.cue(false)
		w.flare.cue(true)
		t.expect(w.pulses == 2, "again after leaving and coming back")
	end)
end
