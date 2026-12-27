--!strict
-- ComboRing (#1203, part of #1175): the combo meter's timer ring around its disc. An ink track,
-- then two clipped halves whose gradients draw how much of the window is left; drain() runs it
-- from full to empty as two linear engine tweens (the second waits through the first with the
-- TweenInfo's delay), never per-frame Lua. It is a countdown, not juice, so reduced motion keeps
-- it. Angles come from shared/ComboMeter.ring.
--
--   local ring = ComboRing.new(env, { parent = disc, theme = Tokens, rules = ComboMeter })
--   ring.drain(1.4); ring.drain(15, 0.2); ring.stop(); ring.fill(0)
local ComboRing = {}

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Enum/NumberSequence(Keypoint)/TweenInfo
	tweens: any, -- TweenService
}

function ComboRing.new(env: Env, o: { parent: any, theme: any, rules: any, tokens: any? })
	local rbx, Theme, t = env.rbx, o.theme, o.tokens or o.theme.base
	local UDim2, W = rbx.UDim2, Theme.stroke.bold
	local function new(class: string, parent: any, props: { [string]: any }): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	-- A round band: a clear circle, its ink-weight stroke inset so a clip never cuts it.
	local function band(parent: any, w: number, x: number, colour: string, clear: number): any
		local f = new("Frame", parent, {
			BackgroundTransparency = 1,
			AnchorPoint = rbx.Vector2.new(0.5, 0.5),
			Size = UDim2.new(w, -2 * W, 1, -2 * W),
			Position = UDim2.fromScale(x, 0.5), -- device-check: ignore (ring art)
		})
		new("UICorner", f, { CornerRadius = rbx.UDim.new(1, 0) })
		return new(
			"UIStroke",
			f,
			{ Thickness = W, Color = rbx.Color3.fromHex(colour), Transparency = clear }
		)
	end
	local frame = new("Frame", o.parent, {
		Name = "TimerRing",
		BackgroundTransparency = 1,
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (centred on the disc)
		Size = UDim2.fromScale(1.3, 1.3),
	})
	band(frame, 1, 0.5, t.ink, 0.55)
	local K = rbx.NumberSequenceKeypoint
	local shown =
		rbx.NumberSequence.new({ K.new(0, 0), K.new(0.5, 0), K.new(0.501, 1), K.new(1, 1) })
	local halves = {}
	for i, side in { { x = 0.5, at = 0 }, { x = 0, at = 1 } } do -- the right half, then the left
		local clip = new("Frame", frame, {
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Size = UDim2.fromScale(0.5, 1),
			Position = UDim2.fromScale(side.x, 0), -- device-check: ignore (ring art)
		})
		halves[i] = new("UIGradient", band(clip, 2, side.at, t.chalk, 0), { Transparency = shown })
	end

	local ring, live = { frame = frame, halves = halves }, {} :: { any }
	function ring.stop()
		for _, tween in live do
			tween:Cancel()
		end
		table.clear(live)
	end
	-- Show `left` (0..1) of the ring at once.
	function ring.fill(left: number)
		ring.stop()
		halves[1].Rotation, halves[2].Rotation = o.rules.ring(left)
	end
	-- Full (or `left` of it, a part-spent cooldown: #1199), then empty as a full ring would over
	-- `time` seconds: the left half drains first, then the right.
	function ring.drain(time: number, left: number?)
		local f, half = math.clamp(left or 1, 0, 1), time / 2
		ring.fill(f)
		local rest = f * time
		local first, E = math.max(rest - half, 0), rbx.Enum -- the left half's seconds
		local legs = {
			{ side = 2, to = 180, time = first, wait = 0 },
			{ side = 1, to = 0, time = math.min(rest, half), wait = first },
		}
		for i, goal in legs do
			local info = rbx.TweenInfo.new(
				goal.time,
				E.EasingStyle.Linear,
				E.EasingDirection.Out,
				0,
				false,
				goal.wait
			)
			live[i] = env.tweens:Create(halves[goal.side], info, { Rotation = goal.to })
			live[i]:Play()
		end
	end
	ring.fill(0)
	return ring
end

return table.freeze(ComboRing)
