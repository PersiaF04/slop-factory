--!strict
-- TapWind (#1137, change 6 of #1131): every Train tap feels like wind. The TAP answers at once
-- with a one-shot swoosh flipbook at the tap point (ParticleEmitter:Emit through FxPool) and a
-- tug on the kite's Beam string (KiteWorld's env.kite.tug); the "+N Breeze" pop and the wind
-- counter's pulse answer the server-confirmed GAIN, so a dropped or rate-limited tap never
-- shows wind it didn't earn. Rapid gains merge into one rising number (shared/WindTap). It all
-- runs through Motion and FxPool: reduced motion and Effects: Lite drop the swoosh, tug and
-- pop, and the counter's number still updates. Client-only; nothing here touches a reward.
--
--   env.tapWind = TapWind.mount(env, { button = trainButton, counter = pill, currency = "Breeze" })
--   env.tapWind.tap()     -- from the Train callback (touch, mouse, keys and pad alike)
--   env.tapWind.gain(n)   -- from the leaderstats change: the n Breeze the server granted

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Device = require(ReplicatedStorage.Framework.device.Device)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Theme = require(ReplicatedStorage.Simulator.Theme)
local WindTap = require(ReplicatedStorage.Simulator.WindTap)

local TapWind = {}

export type Opts = {
	button: GuiButton,
	counter: GuiObject?,
	currency: string,
	sfx: any?, -- plays `cue` at the streak's rising pitch; nil stays silent
	camera: any?, -- shakes on a streak; its own reduced-motion gate applies
	cue: string?, -- the whoosh's cue name (default "slideWhistle")
	numberOnly: boolean?, -- true: a tap shows only the gain's "+N" (no swoosh, no kite tug)
}

function TapWind.mount(env: any, o: Opts)
	local fx, motion, layer = env.fx, env.motion, env.layers.get("FX")
	local phone = Device.read().smallScreen
	local taps, gains = WindTap.new(), WindTap.new()
	local api = {}

	-- Where the last pointer press (or, after a Gust Riding hold, its release) landed on Train;
	-- keys and the pad use the button's centre.
	local pressAt: Vector2?, pressClock = nil, -math.huge
	local function pointer(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then -- device-check: ignore (only where a tap landed; keys and the pad fall back to the centre)
			pressAt, pressClock = Vector2.new(input.Position.X, input.Position.Y), os.clock()
		end
	end
	o.button.InputBegan:Connect(pointer)
	o.button.InputEnded:Connect(pointer)
	local function point(): Vector2 -- screen px, in AbsolutePosition space
		local b = o.button
		local rect = {
			x = b.AbsolutePosition.X,
			y = b.AbsolutePosition.Y,
			w = b.AbsoluteSize.X,
			h = b.AbsoluteSize.Y,
		}
		local at = if pressAt and os.clock() - pressClock <= WindTap.WINDOW then pressAt else nil
		local x, y = WindTap.place(at and at.X, at and at.Y, rect)
		return Vector2.new(x, y)
	end

	-- The swoosh: one pooled emitter on an Attachment, moved under the tap and fired once.
	local anchor: Attachment, emitter: ParticleEmitter? = Instance.new("Attachment"), nil
	local function swoosh(at: Vector2)
		local camera = workspace.CurrentCamera
		if not camera or not motion.enabled() then
			return
		end
		if not emitter then
			local s = WindTap.SWOOSH
			local e = Instance.new("ParticleEmitter")
			e.Texture, e.Rate, e.LockedToPart = s.texture, 0, false
			e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
			e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
			e.Lifetime = NumberRange.new(s.lifetime)
			e.EmissionDirection = Enum.NormalId.Top -- up off the button, toward the kite
			e.Speed, e.Drag, e.SpreadAngle = NumberRange.new(6, 10), 4, Vector2.new(25, 25)
			e.Orientation = Enum.ParticleOrientation.VelocityParallel
			e.Squash = NumberSequence.new(1.5, 0) -- a streak that relaxes as it slows
			e.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.3),
				NumberSequenceKeypoint.new(0.4, 0.8),
				NumberSequenceKeypoint.new(1, 0.2),
			})
			e.Transparency = NumberSequence.new(0.15, 1)
			e.Color =
				ColorSequence.new(Color3.fromHex(Theme.base.chalk), Color3.fromHex(Theme.base.sky))
			e.LightEmission, e.Parent = 0.4, anchor
			anchor.Name, anchor.Parent = "TapWindSwoosh", workspace.Terrain
			emitter = e
		end
		local ray = camera:ScreenPointToRay(at.X, at.Y)
		anchor.WorldCFrame = camera.CFrame.Rotation
			+ ray.Origin
			+ ray.Direction * WindTap.SWOOSH.depth
		fx.particles(emitter, WindTap.SWOOSH.count)
	end

	-- The pop: one pooled label per run, rising as gains merge, then drifting off to fade.
	local current: TextLabel?, base, runs = nil, Vector2.zero, 0
	local function drift(label: TextLabel)
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			motion.tween(stroke, "rise", { Transparency = 1 })
		end
		local up = label.Position - UDim2.fromOffset(0, WindTap.RISE_MAX) -- device-check: ignore (a pop's flight, not HUD layout)
		local tween = motion.tween(label, "rise", { Position = up, TextTransparency = 1 })
		if tween then
			tween.Completed:Once(function()
				fx.release(label)
			end)
		else
			fx.release(label)
		end
	end
	local function fresh(): TextLabel
		local label = fx.lease("label") :: TextLabel -- uncapped: one a run
		local stroke: UIStroke? = label:FindFirstChildOfClass("UIStroke")
		if not stroke then
			label.Name, label.BackgroundTransparency, label.ZIndex = "TapWindPop", 1, 10
			label.AnchorPoint = Vector2.new(0.5, 1)
			label.AutomaticSize, label.Size = Enum.AutomaticSize.XY, UDim2.fromScale(0, 0) -- fits its fixed TextSize
			-- The chunky display face, in chalk on a bold ink outline: it has to read as a reward
			-- over the sky (Persia, 12-29: the small label pop "looks underwhelming").
			label.FontFace = Theme.font("heading", Font, Enum)
			label.TextColor3 = Color3.fromHex(Theme.base.chalk)
			local made = Instance.new("UIStroke")
			made.Color, made.Thickness = Color3.fromHex(Theme.base.ink), Theme.stroke.bold
			made.Parent, stroke = label, made
		end
		label.TextTransparency, (stroke :: UIStroke).Transparency = 0, 0
		label.Parent = layer
		return label
	end

	local tapped = -math.huge -- os.clock() of the player's last tap
	function api.tap()
		tapped = os.clock()
		WindTap.add(taps, 1, os.clock())
		if not o.numberOnly then
			swoosh(point())
			env.kite.tug(WindTap.tug(taps.count)) -- KiteWorld (#1143) owns the string and its gate
		end
		-- Rapid-tap juice (#888): the streak's whoosh pitches up and the view wobbles; both
		-- gates stay theirs (sound setting on Sfx, reduced motion inside CameraFx).
		if o.sfx then
			o.sfx.play(o.cue or "slideWhistle", WindTap.pitch(taps.count))
		end
		if o.camera then
			o.camera.shake(WindTap.shake(taps.count))
		end
	end

	function api.gain(amount: number)
		if amount <= 0 then
			return
		end
		if o.counter then
			motion.scale(o.counter, "pulse")
		end
		-- Only a gain that answers the player's own tap pops a number: Auto Train pays every
		-- second, and its "+24" sat on screen forever, the race included (Persia, 12-29).
		if os.clock() - tapped > WindTap.WINDOW * 2 then
			return
		end
		if not motion.ui() then -- reduced motion: the counter just updates
			if current then
				drift(current)
				current = nil
			end
			return
		end
		local started = WindTap.add(gains, amount, os.clock())
		local new = started or not current
		if new then
			if current then
				drift(current)
			end
			current = fresh()
			base = point() - layer.AbsolutePosition
		end
		local label = current :: TextLabel
		label.Text = WindTap.text(gains, o.currency, Feedback.short)
		label.TextSize = math.round(Theme.size("heading", phone))
		motion.scale(label, "punch") -- every gain slams the number in, so each tap lands
		local at = UDim2.fromOffset(base.X, base.Y - WindTap.LIFT - WindTap.rise(gains)) -- device-check: ignore (a pop's point, not HUD layout)
		if new then
			label.Position = at
		else -- the merged number climbs a step
			motion.tween(label, "pulse", { Position = at })
		end
		runs += 1
		local mine = runs
		task.delay(WindTap.WINDOW, function()
			if runs == mine and current then
				drift(current)
				current = nil
			end
		end)
	end

	return table.freeze(api)
end

return table.freeze(TapWind)
