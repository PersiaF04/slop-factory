--!strict
-- Motion (#1132, the #1131 UI contract): every UI tween in the simulator goes through here, so
-- timings stay one family and ONE gate turns motion off under GuiService.ReducedMotionEnabled,
-- the player's Reduced Motion setting or Effects: Lite. Gated motion snaps to its end state;
-- animation is client-only and never changes what the server granted.
--
--   local motion = env.motion                      -- built once in init.client.luau
--   motion.press(button, art?)                     -- squash 0.94 / hover 1.05 / rest
--   motion.open(panel); motion.close(panel, function() panel.Visible = false end)
--   motion.scale(counter, "pulse")                 -- any scale preset
--   motion.tween(label, "fade", { TextTransparency = 1 })
--   local s = motion.spring(0, function(x) bar.Size = UDim2.fromScale(x, 1) end); s.set(0.6)
--   if motion.enabled() then ... end               -- skip optional juice (sway, shine, shake)
--
-- Scale motion lives on a UIScale named "MotionScale": prefer a visual wrapper to the hit area,
-- and never a node that already has a Layout.scale UIScale.

local Motion = {}

export type Preset = { time: number, style: string, direction: string, scale: number?, from: number? }

local function preset(time: number, style: string, direction: string, scale: number?, from: number?)
	return table.freeze({
		time = time,
		style = style,
		direction = direction,
		scale = scale,
		from = from,
	})
end
Motion.PRESET = table.freeze({
	press = preset(0.1, "Back", "Out", 0.94),
	hover = preset(0.12, "Back", "Out", 1.05),
	rest = preset(0.12, "Back", "Out", 1),
	open = preset(0.18, "Back", "Out", 1, 0.85), -- 0.85 -> 1
	close = preset(0.1, "Quad", "In", 0.85),
	sheet = preset(0.18, "Quint", "Out"), -- a portrait bottom sheet slides up, or springs back (#1197)
	sheetClose = preset(0.14, "Quad", "In"), -- and drops away
	panelUnfold = preset(0.18, "Quad", "Out"), -- a menu card's blank sheet parts from its crease (#1207)
	panelFold = preset(0.14, "Quad", "In"), -- and folds onto it as the card closes
	pulse = preset(0.14, "Back", "Out", 1, 1.15), -- a counter's 1.15 -> 1 bump
	punch = preset(0.2, "Back", "Out", 1, 1.45), -- a gain number's 1.45 -> 1 slam (Train's "+N")
	fade = preset(0.14, "Quad", "Out"),
	scatter = preset(0.16, "Quad", "Out"), -- coins burst out, then
	fly = preset(0.18, "Quad", "In"), -- arc into the counter
	rise = preset(0.6, "Quad", "Out"), -- world FX, not UI: a number pop rises long enough to read
	wipe = preset(0.18, "Quad", "InOut"), -- the zone card's torn-paper sweep in, and out (#1142)
	drop = preset(0.18, "Quad", "In"), -- a broken combo chit tips off its pin and falls (#1203)
})
-- Camera and world timings, not UI (#1142): longer than a tap, still under the same gate.
Motion.WORLD = table.freeze({
	punch = preset(0.35, "Quad", "Out"), -- CameraFx FOV impulse, easing back
	shake = preset(0.4, "Quad", "Out"), -- CameraFx noise wobble, fading
	grade = preset(1.2, "Sine", "InOut"), -- the sky grade toward a new zone
	hold = preset(1.6, "Linear", "In"), -- how long the zone card stays readable
})
-- The critter hatch reveal (#1140, shared/HatchReveal plans the beats): a ceremony, not a tap.
Motion.HATCH = table.freeze({
	brood = preset(0.45, "Sine", "InOut"), -- the egg swells and glows before it moves
	rock = preset(0.16, "Sine", "InOut"), -- the first wobble swing; later ones come faster
	tear = preset(0.2, "Quad", "Out"), -- the paper shell rips and its halves fly apart
	burst = preset(0.3, "Back", "Out", 1, 0.4), -- the critter pops up from 0.4 to full size
	linger = preset(1.4, "Linear", "In"), -- how long the reveal stays readable (common tier)
})
-- The rebirth ceremony (#1145, shared/RebirthFold plans the beats): the screen folds shut
-- like a sheet of paper, the new multiplier is stamped on it, then it unfolds.
Motion.REBIRTH = table.freeze({
	fold = preset(0.32, "Quad", "In"), -- each half swings shut onto the centre crease
	stamp = preset(0.22, "Back", "Out", 1, 1.8), -- the stamp slams down from 1.8x
	unfold = preset(0.36, "Quad", "Out"), -- the halves open back out of the way
})

-- Idle loops (#1144): slow, quiet motion on a few HUD pieces. Each is ONE engine tween that
-- repeats forever (no per-frame Lua): `size` is degrees for sway and px for bob, `gap` the rest
-- between shine sweeps. client/ui/IdleMotion plays, pauses and stops them under the same gate.
local function idle(time: number, style: string, size: number, reverses: boolean, gap: number)
	return table.freeze({
		time = time,
		style = style,
		direction = "InOut",
		size = size,
		reverses = reverses,
		gap = gap,
	})
end
Motion.IDLE = table.freeze({
	sway = idle(2.6, "Sine", 1.5, true, 0), -- a hanging sail swings 1.5 degrees each way
	bob = idle(1.1, "Sine", 3, true, 0), -- the gift floats 3 px up and back
	shine = idle(0.7, "Quad", 0, false, 4), -- a light band crosses the main button every ~5 s
})

-- GuiButton.GuiState -> preset; GuiState covers mouse, touch and gamepad selection alike.
local STATE = { Press = "press", Hover = "hover", Idle = "rest", NonInteractable = "rest" }

export type Env = {
	tweens: any, -- TweenService
	TweenInfo: any,
	Enum: any,
	Instance: any,
	Spring: any, -- packages/framework/src/Spring
	reducedMotion: () -> boolean, -- GuiService.ReducedMotionEnabled or the player's setting
	onStep: ((dt: number) -> ()) -> () -> (), -- per-frame hook; returns a disconnect
}

function Motion.new(env: Env)
	local m = {}
	local lite = false

	-- False under reduced motion or Effects: Lite. Optional costly juice (particles, shakes,
	-- sways, highlights) checks this and skips.
	function m.enabled(): boolean
		return not lite and not env.reducedMotion()
	end

	-- False only under reduced motion. UI tweens (a pop, a punch, a panel opening) cost next to
	-- nothing, so Lite keeps them: Lite cuts particles, Highlights and moving foliage (#1569).
	-- Before this split, Auto + Roblox's "Automatic" quality (most players) ran Lite and every
	-- tween snapped, so the game looked static (Persia, 12-29: "looks underwhelming").
	function m.ui(): boolean
		return not env.reducedMotion()
	end

	-- Effects: Full / Lite (the #1131 change-15 setting calls this).
	function m.setLite(on: boolean)
		lite = on
	end

	-- True on Effects: Lite only (not reduced motion): costly still effects, like blur, skip.
	function m.lite(): boolean
		return lite
	end

	function m.info(name: string): any
		local p: Preset = assert(
			(Motion.PRESET :: any)[name]
				or (Motion.WORLD :: any)[name]
				or (Motion.HATCH :: any)[name]
				or (Motion.REBIRTH :: any)[name],
			`Motion: no preset {name}`
		)
		local E = env.Enum
		return env.TweenInfo.new(p.time, E.EasingStyle[p.style], E.EasingDirection[p.direction])
	end

	-- A forever-repeating TweenInfo for a Motion.IDLE loop: mirrored, or resting `gap` s between runs.
	function m.loop(name: string): any
		local p = assert((Motion.IDLE :: any)[name], `Motion: no idle loop {name}`)
		local E = env.Enum
		return env.TweenInfo.new(
			p.time,
			E.EasingStyle[p.style],
			E.EasingDirection[p.direction],
			-1,
			p.reverses,
			p.gap
		)
	end

	-- Tween `goal` on `instance` with a preset; when gated, set it at once and return nil.
	function m.tween(instance: any, name: string, goal: { [string]: any }): any?
		local info = m.info(name)
		if not m.ui() then
			for k, v in goal do
				instance[k] = v
			end
			return nil
		end
		local tween = env.tweens:Create(instance, info, goal)
		tween:Play()
		return tween
	end

	function m.scaleOf(gui: any): any
		local s = gui:FindFirstChild("MotionScale")
		if not s then
			s = env.Instance.new("UIScale")
			s.Name, s.Parent = "MotionScale", gui
		end
		return s
	end

	-- Run a scale preset on `gui`'s MotionScale (from its `from` scale when it has one).
	function m.scale(gui: any, name: string): any?
		local p: Preset = (Motion.PRESET :: any)[name]
			or (Motion.HATCH :: any)[name]
			or (Motion.REBIRTH :: any)[name]
		assert(p and p.scale, `Motion: {name} is not a scale preset`)
		local s = m.scaleOf(gui)
		if p.from and m.ui() then
			s.Scale = p.from
		end
		return m.tween(s, name, { Scale = p.scale })
	end

	function m.open(gui: any): any?
		return m.scale(gui, "open")
	end

	-- Shrink out, then `done` (also at once when gated).
	function m.close(gui: any, done: (() -> ())?): any?
		local tween = m.scale(gui, "close")
		if done and tween then
			tween.Completed:Once(done)
		elseif done then
			done()
		end
		return tween
	end

	-- Press / hover / rest from a GuiButton's GuiState onto `visual` (default the button; pass
	-- the art when it sits inside a larger hit region). Returns a disconnect.
	function m.press(button: any, visual: any?): () -> ()
		local c = button:GetPropertyChangedSignal("GuiState"):Connect(function()
			m.scale(visual or button, STATE[button.GuiState.Name] or "rest")
		end)
		return function()
			c:Disconnect()
		end
	end

	-- One retargetable spring (framework Spring) driving onValue; settles, then sleeps.
	function m.spring(initial: number, onValue: (number) -> (), damping: number?, hz: number?)
		local s = env.Spring.new(initial, damping or 0.7, hz or 3)
		local goal, stop, h = initial, nil :: (() -> ())?, {}
		function h.stop()
			if stop then
				stop()
				stop = nil
			end
		end
		function h.snap(x: number)
			h.stop()
			goal, s.position, s.velocity = x, x, 0
			onValue(x)
		end
		function h.set(x: number)
			goal = x
			if not m.ui() then
				return h.snap(x)
			end
			stop = stop
				or env.onStep(function(dt: number)
					env.Spring.step(s, goal, dt)
					onValue(s.position)
					if math.abs(s.position - goal) < 1e-3 and math.abs(s.velocity) < 1e-3 then
						h.snap(goal)
					end
				end)
		end
		return h
	end

	return table.freeze(m)
end

return table.freeze(Motion)
