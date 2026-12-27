-- IconArt (#1194): one Icons medallion as Frames under the Lune roblox fake. Every shape is a
-- token-coloured Frame on the chit, an event theme recolours it, and the wobble always settles
-- upright: gated motion sets the end state at once.
local roblox = require("@lune/roblox")
local IconArt = require("../templates/simulator/src/client/ui/IconArt")
local Icons = require("../templates/simulator/src/shared/Icons")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(enabled: boolean, tokens: any?)
	local log = { scales = 0 }
	local motion = {
		enabled = function()
			return enabled
		end,
		scale = function()
			log.scales += 1
		end,
		tween = function(inst: any, _preset: string, goal: any)
			log.from = inst.Rotation
			inst.Rotation = goal.Rotation -- the fake settles at once, like a gated tween
		end,
	}
	return { rbx = roblox, motion = motion, theme = Theme, tokens = tokens }, log
end

return function(t)
	t.test("a square icon: a flat chit and one Frame per cut shape", function()
		local env = rig(true)
		local art = Icons.menu("spin")
		local icon = IconArt.new(env, art)
		local chit = icon.frame:FindFirstChild("Chit") :: any
		t.expect(icon.frame:FindFirstChildOfClass("UIAspectRatioConstraint"), "square")
		-- Flat: no drop shadow under the chit (Persia, 12-27: "genuine ai slop").
		t.expect(not icon.frame:FindFirstChild("Shadow"), "no shadow")
		t.expect(chit.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.premium), "chit token")
		t.expect(chit:FindFirstChildOfClass("UIStroke"), "an ink rim")
		t.expect(chit:FindFirstChildOfClass("UIGradient"), "a top-lit sheen")
		for i, piece in art.pieces do
			local shape = chit:FindFirstChild(`Cut{i}`) :: any
			t.expect(shape.BackgroundColor3 == roblox.Color3.fromHex(Theme.base[piece.tone]), `{i}`)
			t.expect(shape.Rotation == piece.r and shape.ZIndex == i + 1, `cut {i} laid in order`)
			t.expect(
				(shape:FindFirstChildOfClass("UICorner") ~= nil) == (piece.round == true),
				"round"
			)
		end
	end)

	t.test("an event theme recolours the medallion", function()
		local look = Theme.event(Theme.base, "#ff6fae")
		local icon = IconArt.new((rig(true, look)), Icons.currency("Breeze"))
		local chit = icon.frame:FindFirstChild("Chit") :: any
		t.expect(chit.BackgroundColor3 == roblox.Color3.fromHex(look.sky), "the event's sky")
	end)

	t.test("bump pulses and wobbles; reduced motion settles upright with no tip", function()
		local env, log = rig(true)
		local icon = IconArt.new(env, Icons.menu("shop"))
		icon.bump()
		t.expect(log.scales == 1 and log.from == -IconArt.WOBBLE, "tips, then settles")
		t.expect(icon.frame.Chit.Rotation == 0, "upright")
		local gated, glog = rig(false)
		local still = IconArt.new(gated, Icons.menu("shop"))
		still.wobble()
		t.expect(glog.from == 0 and still.frame.Chit.Rotation == 0, "never tips when gated")
	end)
end
