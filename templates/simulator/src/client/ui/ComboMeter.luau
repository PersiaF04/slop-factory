--!strict
-- ComboMeter (#1203, part of #1175): the Momentum combo counter beside Train. It shows from a
-- two-tap streak: every step paints the ComboChit's disc hotter and punches it harder, every 5th
-- level and the cap shake it with a Feedback beat, and the ComboRing drains until the combo
-- would break; then the chit tips off its pin and falls as torn flecks fly. Rules live in
-- shared/ComboMeter. Built once: the shake spring sleeps when settled, flecks are FxPool's, and
-- reduced motion or Lite snap the juice. The server decides the combo; this only shows it.
--
--   local meter = ComboMeter.new(env, { theme = Tokens, rules = ComboMeter, max = 21, window = 1.5 })
--   meter.root.Parent = gui; meter.set(player:GetAttribute("Combo")); meter.tapped()
local ComboChit = require("./ComboChit")
local ComboRing = require("./ComboRing")
local ComboMeter = {}

ComboMeter.TIP = 18 -- degrees a broken chit tips as it falls
ComboMeter.FLECKS = 3 -- torn paper bits a break throws, inside FxPool's image pool

-- env.rbx carries ComboChit's and ComboRing's globals; `ping` is Player:GetNetworkPing and
-- `milestone` plays a "reward" or "wow" Feedback beat.
export type Env = { rbx: any, motion: any, fx: any, tweens: any, delay: (number, () -> ()) -> () }
export type Opts = ComboChit.Opts & {
	window: number,
	ping: (() -> number)?,
	milestone: ((kind: "reward" | "wow", target: any) -> ())?,
}

function ComboMeter.new(env: Env, o: Opts)
	local motion, rules = env.motion, o.rules
	local art = ComboChit.new(env, o)
	local ring =
		ComboRing.new(env, { parent = art.disc, theme = o.theme, rules = rules, tokens = o.tokens })
	local meter = { root = art.root, art = art, ring = ring }
	local level, gen, dropping = 1, 0, nil :: any
	local UDim2, REST = env.rbx.UDim2, ComboChit.REST
	local fall = UDim2.new(1, 0, 0.5, o.theme.radius.large) -- device-check: ignore (a break's fall)
	local shake = motion.spring(0, function(x: number)
		art.chit.Rotation = REST + x
	end, rules.SHAKE.damping, rules.SHAKE.hz)
	-- Torn paper bits in the disc's heat fly down off it, then go back to the pool.
	local function flecks()
		for i = 1, ComboMeter.FLECKS do
			local piece = env.fx.lease("image")
			if not piece then
				break
			end
			piece.Image, piece.ImageTransparency, piece.BackgroundTransparency = "", 1, 0
			piece.BackgroundColor3 = art.disc.BackgroundColor3
			piece.AnchorPoint, piece.Size = env.rbx.Vector2.new(0.5, 0.5), UDim2.fromScale(0.3, 0.2)
			piece.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (the disc centre)
			piece.Rotation, piece.ZIndex, piece.Parent = i * 60, 0, art.disc
			local fly = motion.tween(piece, "scatter", {
				Position = UDim2.fromScale(0.5 + (i - 2) * 0.9, 1.5), -- device-check: ignore (a fleck's fall)
				Rotation = i * 60 + 180,
				BackgroundTransparency = 1,
			})
			local function back()
				piece.Rotation = 0 -- the image pool also serves coins, which never set it
				env.fx.release(piece)
			end
			if fly then
				fly.Completed:Once(back)
			else
				back()
			end
		end
	end
	-- The streak is over: the ring stops, flecks fly and the chit tips off its pin and falls.
	local function broke()
		gen += 1
		ring.stop()
		if not motion.enabled() then
			art.root.Visible = false
			return
		end
		shake.snap(0)
		flecks()
		local tween =
			motion.tween(art.chit, "drop", { Rotation = REST + ComboMeter.TIP, Position = fall })
		dropping = tween
		if not tween then
			art.root.Visible = false
			return
		end
		tween.Completed:Once(function()
			if dropping == tween then -- else a newer combo already put the chit back up
				dropping, art.root.Visible = nil, false
			end
		end)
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
			if art.root.Visible and not dropping then -- else the ring ran out before the reset
				broke()
			end
			return
		elseif kind == "none" then
			return
		end
		local drop = dropping
		dropping = nil
		if drop then
			drop:Cancel()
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
		if (kind == "milestone" or kind == "cap") and motion.enabled() then
			shake.snap(rules.SHAKE.kick) -- the underdamped spring wobbles it back to rest
			shake.set(0)
		end
		if (kind == "milestone" or kind == "cap") and o.milestone then
			local beat: "reward" | "wow" = if kind == "cap" then "wow" else "reward"
			o.milestone(beat, art.disc)
		end
		restart()
	end
	-- A hands-on Train tap: the server holds a capped combo without changing it, so a tap while
	-- the meter shows restarts the timer (a late tap's reset still arrives as set(1)).
	function meter.tapped()
		if art.root.Visible and not dropping then
			restart()
		end
	end
	return meter
end

return table.freeze(ComboMeter)
