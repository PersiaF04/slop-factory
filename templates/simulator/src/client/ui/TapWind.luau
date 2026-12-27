--!strict
-- TapWind (#1137, change 6 of #1131): every Train tap feels like wind. The TAP answers at once
-- with a one-shot swoosh flipbook at the tap point (ParticleEmitter:Emit through FxPool) and
-- the kite tugging on its Beam string; the "+N Breeze" pop and the wind counter's pulse answer
-- the server-confirmed GAIN, so a dropped or rate-limited tap never shows wind it didn't earn.
-- Rapid gains merge into one rising number (shared/WindTap). It all runs through Motion and
-- FxPool: reduced motion and Effects: Lite drop the swoosh, tug and pop, and the counter's
-- number still updates. Client-only; nothing here touches a reward.
--
--   env.tapWind = TapWind.mount(env, { button = trainButton, counter = pill, currency = "Breeze" })
--   env.tapWind.tap()     -- from the Train callback (touch, mouse, keys and pad alike)
--   env.tapWind.gain(n)   -- from the leaderstats change: the n Breeze the server granted

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Device = require(ReplicatedStorage.Framework.device.Device)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Theme = require(ReplicatedStorage.Simulator.Theme)
local WindTap = require(ReplicatedStorage.Simulator.WindTap)

local TapWind = {}

export type Opts = { button: GuiButton, counter: GuiObject?, currency: string }

function TapWind.mount(env: any, o: Opts)
	local fx, motion, layer = env.fx, env.motion, env.layers.get("FX")
	local phone = Device.read().smallScreen
	local taps, gains = WindTap.new(), WindTap.new()
	local api = {}

	-- Where the last pointer press landed on Train; keys and the pad use the button's centre.
	local pressAt: Vector2?, pressClock = nil, -math.huge
	o.button.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then -- device-check: ignore (only where a tap landed; keys and the pad fall back to the centre)
			pressAt, pressClock = Vector2.new(input.Position.X, input.Position.Y), os.clock()
		end
	end)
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

	-- The tug: the local kite's string (PlayerKites' Beam off KiteGrip) rides one spring from
	-- its rest curve toward taut and wobbles back. A respawned string is found afresh.
	local beam: Beam?, rest0, rest1 = nil, 0, 0
	local t = WindTap.TUG
	local spring = motion.spring(0, function(f: number)
		if beam then
			beam.CurveSize0, beam.CurveSize1 = WindTap.curve(rest0, rest1, f)
		end
	end, t.damping, t.hz)
	local function kiteString(): Beam?
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if beam and root and beam.Parent == root then
			return beam
		end
		for _, child in if root then root:GetChildren() else {} do
			if child:IsA("Beam") and child.Attachment0 and child.Attachment0.Name == "KiteGrip" then
				return child
			end
		end
		return nil
	end
	local tugs = 0
	local function tug(count: number)
		if env.kite then -- KiteWorld (#1143) owns the string where it runs: its own tug hook
			env.kite.tug(WindTap.tug(count))
			return
		end
		local found = kiteString()
		if found ~= beam then
			spring.snap(0) -- the old string back at rest before letting it go
			beam = found
			if found then
				rest0, rest1 = found.CurveSize0, found.CurveSize1
			end
		end
		if not beam or not motion.enabled() then
			return
		end
		spring.set(WindTap.tug(count))
		tugs += 1
		local mine = tugs
		task.delay(t.hold, function()
			if tugs == mine then
				spring.set(0)
			end
		end)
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
			label.FontFace = Theme.font("number", Font, Enum)
			label.TextColor3 = Color3.fromHex(Theme.base.chalk)
			local made = Instance.new("UIStroke")
			made.Color, made.Thickness = Color3.fromHex(Theme.base.ink), Theme.stroke.regular
			made.Parent, stroke = label, made
		end
		label.TextTransparency, (stroke :: UIStroke).Transparency = 0, 0
		label.Parent = layer
		return label
	end

	function api.tap()
		WindTap.add(taps, 1, os.clock())
		swoosh(point())
		tug(taps.count)
	end

	function api.gain(amount: number)
		if amount <= 0 then
			return
		end
		if o.counter then
			motion.scale(o.counter, "pulse")
		end
		if not motion.enabled() then -- the counter just updates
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
		label.TextSize = math.round(Theme.size("number", phone) * WindTap.grow(gains))
		local at = UDim2.fromOffset(base.X, base.Y - WindTap.LIFT - WindTap.rise(gains)) -- device-check: ignore (a pop's point, not HUD layout)
		if new then
			label.Position = at
		else -- the merged number climbs a step
			motion.tween(label, "pulse", { Position = at })
		end
		motion.scale(label, "pulse")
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
