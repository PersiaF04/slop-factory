--!strict
-- ComboMeter (#1203, part of #1175): the Momentum combo counter beside Train. It shows from a
-- two-tap streak: every step paints the ComboChit's disc hotter and punches it harder, every 5th
-- level and the cap sound a Feedback beat, and the ComboRing drains until the combo would break,
-- then the chit goes. Rules live in shared/ComboMeter. Built once; nothing runs per frame. The
-- server decides the combo; this only shows it.
--
--   local meter = ComboMeter.new(env, { theme = Tokens, rules = ComboMeter, max = 21, window = 1.5 })
--   meter.root.Parent = gui; meter.set(player:GetAttribute("Combo")); meter.tapped()
local ComboChit = require("./ComboChit")
local ComboRing = require("./ComboRing")
local ComboMeter = {}

-- env.rbx carries ComboChit's and ComboRing's globals; `ping` is Player:GetNetworkPing and
-- `milestone` plays a "reward" or "wow" Feedback beat.
export type Env = { rbx: any, motion: any, fx: any, tweens: any, delay: (number, () -> ()) -> () }
export type Opts = ComboChit.Opts & {
	window: number,
	ping: (() -> number)?,
	milestone: ((kind: string, target: any) -> ())?,
}

function ComboMeter.new(env: Env, o: Opts)
	local motion, rules = env.motion, o.rules
	local art = ComboChit.new(env, o)
	local ring =
		ComboRing.new(env, { parent = art.disc, theme = o.theme, rules = rules, tokens = o.tokens })
	local meter = { root = art.root, art = art, ring = ring }
	local level, gen = 1, 0
	-- The streak is over: the ring stops and the chit goes.
	local function broke()
		gen += 1
		ring.stop()
		art.root.Visible = false
	end
	-- The ring runs the window (less the tap's trip to the server), then the combo breaks.
	local function restart()
		gen += 1
		local mine, time = gen, rules.window(o.window, o.ping and o.ping())
		ring.drain(time)
		env.delay(time, function()
			if gen == mine then
				broke()
			end
		end)
	end
	-- Show the server's combo: its beat (rise, milestone, cap, hold or break), heat and timer.
	function meter.set(combo: number?)
		local kind = rules.step(level, combo, o.max)
		level = combo or 1
		if kind == "break" then
			if art.root.Visible then -- else the ring ran out before the server's reset arrived
				broke()
			end
			return
		elseif kind == "none" then
			return
		end
		art.pose()
		art.root.Visible = true
		art.paint(level)
		if kind ~= "hold" then -- a hold is a tap at the cap: the timer restarts, no punch
			local s = motion.scaleOf(art.disc)
			if motion.enabled() then
				s.Scale = rules.punch(level, o.max)
			end
			motion.tween(s, "pulse", { Scale = 1 })
		end
		if (kind == "milestone" or kind == "cap") and o.milestone then
			o.milestone(if kind == "cap" then "wow" else "reward", art.disc)
		end
		restart()
	end
	-- A hands-on Train tap: the server holds a capped combo without changing it, so a tap while
	-- the meter shows restarts the timer (a late tap's reset still arrives as set(1)).
	function meter.tapped()
		if art.root.Visible then
			restart()
		end
	end
	return meter
end

return table.freeze(ComboMeter)
