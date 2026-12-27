--!strict
-- TapWind (#1137, change 6 of #1131): every Train tap feels like wind. The "+N Breeze" pop at
-- the tap point and the wind counter's pulse answer the server-confirmed GAIN, never the tap,
-- so a dropped or rate-limited tap never shows wind it didn't earn. Rapid gains merge into one
-- rising number (shared/WindTap). It all runs through Motion and FxPool: reduced motion and
-- Effects: Lite drop the pop, and the counter's number still updates. Client-only; nothing
-- here touches a reward.
--
--   env.tapWind = TapWind.mount(env, { button = trainButton, counter = pill, currency = "Breeze" })
--   env.tapWind.gain(n)   -- from the leaderstats change: the n Breeze the server granted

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
	local gains = WindTap.new()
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
