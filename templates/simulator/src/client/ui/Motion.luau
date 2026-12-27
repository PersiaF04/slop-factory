--!strict
-- Motion (#1132, the #1131 UI contract): every UI tween in the simulator goes through here, so
-- timings stay one family and ONE gate turns motion off under GuiService.ReducedMotionEnabled,
-- the player's Reduced Motion setting or Effects: Lite. Gated motion snaps to its end state;
-- animation is client-only and never changes what the server granted.
--
--   local motion = env.motion                      -- built once in init.client.luau
--   motion.tween(label, "fade", { TextTransparency = 1 })
--   if motion.enabled() then ... end               -- skip optional juice (sway, shine, shake)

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
	pulse = preset(0.14, "Back", "Out", 1, 1.15), -- a counter's 1.15 -> 1 bump
	fade = preset(0.14, "Quad", "Out"),
})

export type Env = {
	tweens: any, -- TweenService
	TweenInfo: any,
	Enum: any,
	Instance: any,
	reducedMotion: () -> boolean, -- GuiService.ReducedMotionEnabled or the player's setting
}

function Motion.new(env: Env)
	local m = {}
	local lite = false

	-- False under reduced motion or Effects: Lite. Optional juice checks this and skips.
	function m.enabled(): boolean
		return not lite and not env.reducedMotion()
	end

	-- Effects: Full / Lite (the #1131 change-15 setting calls this).
	function m.setLite(on: boolean)
		lite = on
	end

	function m.info(name: string): any
		local p: Preset = assert((Motion.PRESET :: any)[name], `Motion: no preset {name}`)
		local E = env.Enum
		return env.TweenInfo.new(p.time, E.EasingStyle[p.style], E.EasingDirection[p.direction])
	end

	-- Tween `goal` on `instance` with a preset; when gated, set it at once and return nil.
	function m.tween(instance: any, name: string, goal: { [string]: any }): any?
		local info = m.info(name)
		if not m.enabled() then
			for k, v in goal do
				instance[k] = v
			end
			return nil
		end
		local tween = env.tweens:Create(instance, info, goal)
		tween:Play()
		return tween
	end

	return table.freeze(m)
end

return table.freeze(Motion)
