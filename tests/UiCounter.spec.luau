-- Counter (#1135): the outlined currency read-out — paper-cut icon (#1194) + big number, fixed TextSize
-- (no TextScaled), count-up on the motion spring and an AbsolutePosition-space anchor for
-- the FX layer's coin landings. Runs under the Lune roblox fake with a fake motion.
local roblox = require("@lune/roblox")
local Counter = require("../templates/simulator/src/client/ui/Counter")
local IconArt = require("../templates/simulator/src/client/ui/IconArt")
local Icons = require("../templates/simulator/src/shared/Icons")
local Theme = require("../templates/simulator/src/shared/Theme")
local Rules = require("../templates/simulator/src/shared/Rules")

-- A fake env.motion: spring captures its onValue so the spec steps it by hand; scale notes
-- the pulse; enabled=false drives the gated path (spring.set snaps at once).
local function rig(phone: boolean?)
	local pulses, wobbles = 0, 0
	local springs = {}
	local motion = {
		enabled = function()
			return false
		end,
		spring = function(_, onValue: any, _d: any?, _h: any?)
			local s = { onValue = onValue }
			function s.set(x: number)
				onValue(x) -- gated: snap to the goal
			end
			function s.snap(x: number)
				onValue(x)
			end
			function s.stop() end
			table.insert(springs, s)
			return s
		end,
		scale = function()
			pulses += 1
		end,
		tween = function(_, preset: string, goal: any)
			wobbles += if preset == "pulse" and goal.Rotation == 0 then 1 else 0
		end,
	}
	local env = {
		rbx = roblox,
		motion = motion,
		theme = Theme,
		abbreviate = Rules.abbreviate,
		phone = phone,
	}
	env.icon = function(currency: string)
		return IconArt.new(env, Icons.currency(currency))
	end
	return env, springs, function()
		return pulses, wobbles
	end
end

return function(t)
	t.test("a paper-cut icon and an outlined number with fixed size, no panel behind", function()
		local env = rig()
		local c = Counter.new(env, { currency = "Breeze" })
		t.expect(c.frame.ClassName == "Frame" and c.frame.BackgroundTransparency == 1, "no pill")
		local icon = c.frame:FindFirstChild("Icon") :: any
		local num = c.frame:FindFirstChild("Number") :: any
		t.expect(
			icon.ClassName == "Frame" and icon:FindFirstChild("Chit"),
			"the medallion, no glyph"
		)
		t.expect(
			icon.Size.X.Offset == math.round(Theme.size("number") * Counter.ICON),
			"sized to the digits"
		)
		t.expect(num.Text == "0", "starts at zero")
		t.expect(
			num.AutomaticSize == roblox.Enum.AutomaticSize.XY and num.TextScaled ~= true,
			"AutomaticSize, never TextScaled"
		)
		local stroke = num:FindFirstChildOfClass("UIStroke") :: any
		t.expect(
			stroke.ApplyStrokeMode == roblox.Enum.ApplyStrokeMode.Contextual
				and stroke.Thickness == Theme.stroke.bold,
			"thick ink outline"
		)
		t.expect(num.TextSize == Theme.size("number"), "desktop breakpoint")
	end)

	t.test("phone breakpoint uses the smaller number size", function()
		local env = rig(true)
		local c = Counter.new(env, { currency = "Gems" })
		t.expect(c.frame.Number.TextSize == Theme.size("number", true), "phone size")
	end)

	t.test("set snaps to the value; countUp retargets and pulses", function()
		local env, springs, pulses = rig()
		local c = Counter.new(env, { currency = "Breeze" })
		c.set(1500)
		t.expect(c.frame.Number.Text == "1.5K", "abbreviated snap")
		c.set(2400, true)
		t.expect(c.frame.Number.Text == "2.4K", "counted to the granted value")
		local pulsed, wobbled = pulses()
		t.expect(pulsed == 1 and wobbled == 1, "a pulse and an icon wobble when it lands")
		t.expect(#springs == 1, "one spring per counter")
		c.set(50, true) -- counting down is allowed but the same path
		t.expect(c.frame.Number.Text == "50", "retarget renders the new value")
	end)

	t.test("anchor returns the read-out's centre in AbsolutePosition space", function()
		local env = rig()
		local c = Counter.new(env, { currency = "Shards" })
		c.frame.AbsolutePosition = roblox.Vector2.new(100, 20)
		c.frame.AbsoluteSize = roblox.Vector2.new(80, 30)
		local at = c.anchor()
		t.expect(at.X == 140 and at.Y == 35, `centre ({at.X},{at.Y})`)
	end)
end
