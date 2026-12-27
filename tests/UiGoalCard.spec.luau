-- GoalCard (#1178): a pooled card's states. Open shows the percent and a part-filled bar. Ready
-- shows Ready!, Go, a premium edge and a bounce each beat. Done is stamped once, and Go opens
-- only on a ready card. Runs under the Lune roblox fake with gated motion.
local roblox = require("@lune/roblox")
local GoalCard = require("../templates/simulator/src/client/ui/GoalCard")
local GoalIcons = require("../templates/simulator/src/shared/GoalIcons")
local Rules = require("../templates/simulator/src/shared/Rules")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local log = { pulses = {}, gos = {}, drops = 0 }
	local function drop()
		log.drops += 1
	end
	local motion = {
		enabled = function()
			return log.moving == true
		end,
		spring = function(_, onValue: any)
			return { set = onValue, snap = onValue, stop = function() end }
		end,
		scale = function(gui: any, preset: string)
			table.insert(log.pulses, `{gui.Name}:{preset}`)
		end,
		tween = function(inst: any, _: string, goal: any)
			for k, v in goal do
				inst[k] = v -- gated: the end state at once
			end
		end,
		press = function()
			return drop
		end,
	}
	local c = GoalCard.new({ rbx = roblox, theme = Theme, motion = motion, phone = true }, {
		text = Rules.GOAL_TEXT,
		icons = GoalIcons,
		bind = function(_, fn)
			log.tap = fn
			return drop
		end,
		onGo = function(kind)
			table.insert(log.gos, kind)
		end,
	})
	return c, c.root:FindFirstChild("Face") :: any, log
end

local function card(state: string, fill: number, kind: string?): any
	kind = kind or "egg"
	return { id = `{kind}:1`, kind = kind, text = "Hatch a Breeze Egg", fill = fill, state = state }
end

return function(t)
	t.test("an open card: the goal, its percent and a part-filled bar", function()
		local c, face = rig()
		c.show(card("open", 0.42), 0)
		t.expect(c.root.Visible and face.Title.Text == "Hatch a Breeze Egg", "the goal")
		t.expect(face.Chip.Text == "42%" and not face.Go.Visible and not face.Stamp.Visible)
		t.expect(math.abs(face.Bar.Fill.Size.X.Scale - 0.42) < 1e-6, "the bar fill")
		t.expect(face.Medal.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.sky), "painted")
	end)

	t.test("a ready card glows and bounces on each beat, and Go opens its kind", function()
		local c, face, log = rig()
		c.show(card("ready", 1), 0)
		t.expect(face.Chip.Text == Rules.GOAL_TEXT.ready and face.Go.Visible, "Ready! and Go")
		t.expect(face.UIStroke.Color == roblox.Color3.fromHex(Theme.base.premium), "the glow")
		c.show(card("ready", 1), 0.5)
		t.expect(#log.pulses == 1, "no bounce between beats")
		c.show(card("ready", 1), GoalCard.BEAT)
		t.expect(#log.pulses == 2 and log.pulses[2] == "Medal:pulse", "a bounce each beat")
		t.expect(face.UIStroke.Transparency == 0, "reduced motion: the glow holds lit")
		log.moving = true
		c.show(card("ready", 1), 2 * GoalCard.BEAT)
		t.expect(face.UIStroke.Transparency > 0, "with motion the glow breathes")
		log.tap()
		t.expect(log.gos[1] == "egg", "Go opens the egg's panel")
	end)

	t.test("a finished card is stamped once, and Go does nothing off a ready card", function()
		local c, face, log = rig()
		c.show(card("done", 1, "upgrade"), 0)
		c.show(card("done", 1, "upgrade"), 5)
		t.expect(face.Stamp.Visible and not face.Chip.Visible and not face.Go.Visible, "stamped")
		t.expect(#log.pulses == 1 and log.pulses[1] == "Stamp:pulse", "it thumps down once")
		log.tap()
		t.expect(#log.gos == 0, "no Go on a stamped card")
		c.show(nil)
		t.expect(not c.root.Visible, "an unused slot hides")
		c.stop()
		t.expect(log.drops == 2, "the press and tap connections drop")
	end)
end
