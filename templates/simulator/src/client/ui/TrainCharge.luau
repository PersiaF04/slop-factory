--!strict
-- TrainCharge (#1204, part of #1175): the Train button, upgraded. A charge ring around its
-- medallion fills with the server's Momentum combo, coloured by the power tier the server's
-- Upgrade level has reached (a tier-up pops it); a press sinks the paper card;
-- each confirmed Breeze gain bursts paper bits into the counter (throttled, FxPool-capped); an
-- "Auto" tag shows while an existing autoTrain pass is owned and pulses on hands-free gains.
-- Rules live in shared/TrainPower. Built once, never per frame (the ring's spring sleeps when
-- settled); reduced motion and Effects: Lite snap it all through Motion and FxPool.
--
--   require(script.ui.TrainCharge).mount(env, { button = trainButton, counter = pill, config = Config })

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Device = require(ReplicatedStorage.Framework.device.Device)
local Rules = require(ReplicatedStorage.Simulator.Rules)
local Theme = require(ReplicatedStorage.Simulator.Theme)
local TrainPower = require(ReplicatedStorage.Simulator.TrainPower)

local TrainCharge = {}

export type Opts = { button: GuiButton, counter: GuiObject?, config: any }

local BAND = Theme.stroke.bold
local SHOWN = NumberSequence.new({ -- one half of the gradient drawn, the other clear
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.501, 1),
	NumberSequenceKeypoint.new(1, 1),
})

local function hex(token: string): Color3
	return Color3.fromHex((Theme.base :: any)[token])
end
-- A round band: a clear circle with an ink-weight stroke inset so clipping never cuts it.
local function band(name: string, parent: Instance, w: number, x: number): (Frame, UIStroke)
	local f = Instance.new("Frame")
	f.Name, f.BackgroundTransparency, f.AnchorPoint = name, 1, Vector2.new(0.5, 0.5)
	f.Size = UDim2.new(w, -2 * BAND, 1, -2 * BAND)
	f.Position = UDim2.fromScale(x, 0.5) -- device-check: ignore (ring art inside the medallion)
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(1, 0), f
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.ApplyStrokeMode = BAND, Enum.ApplyStrokeMode.Border
	stroke.Parent, f.Parent = f, parent
	return f, stroke
end

function TrainCharge.mount(env: any, o: Opts)
	local motion, fx, player = env.motion, env.fx, Players.LocalPlayer
	local button, wrap = o.button, o.button.Parent :: GuiObject
	local icon = wrap:FindFirstChild("Icon") :: GuiObject?

	-- The ring: an ink track, then two clipped halves whose gradients sweep the fill clockwise.
	local ring = Instance.new("Frame")
	ring.Name, ring.BackgroundTransparency, ring.ZIndex = "ChargeRing", 1, 0
	ring.AnchorPoint, ring.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(1.22, 1.22)
	ring.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred on the medallion)
	ring.Parent = icon or wrap
	local _, track = band("Track", ring, 1, 0.5)
	track.Color, track.Transparency = hex("ink"), 0.55
	local halves, strokes = {}, {}
	for i, side in { { x = 0.5, at = 0 }, { x = 0, at = 1 } } do -- right half, then left
		local clip = Instance.new("Frame")
		clip.Name, clip.BackgroundTransparency, clip.ClipsDescendants = `Half{i}`, 1, true
		clip.Size, clip.Parent = UDim2.fromScale(0.5, 1), ring
		clip.Position = UDim2.fromScale(side.x, 0) -- device-check: ignore (ring art)
		local _, stroke = band("Fill", clip, 2, side.at)
		local sweep = Instance.new("UIGradient")
		sweep.Transparency, sweep.Parent = SHOWN, stroke
		halves[i], strokes[i] = sweep, stroke
	end
	local charge = motion.spring(0, function(f: number)
		halves[1].Rotation, halves[2].Rotation = TrainPower.ring(f)
	end)
	charge.snap(0)
	local beat = 0 -- the server resets the combo on the next tap after a gap: drain it then
	local function combo()
		charge.set(TrainPower.fill(player:GetAttribute("Combo"), Rules.COMBO.max))
		beat += 1
		local mine = beat
		task.delay(Rules.COMBO.window, function()
			if beat == mine then
				charge.set(0)
			end
		end)
	end
	player:GetAttributeChangedSignal("Combo"):Connect(combo)

	local shown = 0
	local function tier()
		local index, tone = TrainPower.tier(player:GetAttribute("Upgrade"))
		for _, stroke in strokes do
			stroke.Color = hex(tone)
		end
		if shown ~= 0 and index > shown then
			motion.scale(ring, "pulse") -- a new power tier pops
		end
		shown = index
	end
	player:GetAttributeChangedSignal("Upgrade"):Connect(tier)
	tier()
	combo()

	-- The press squash: the card (and its medallion) sink, then spring back.
	local rest, iconRest = button.Position, icon and icon.Position
	local sink = UDim2.fromOffset(0, BAND) -- device-check: ignore (a press's sink, not layout)
	button:GetPropertyChangedSignal("GuiState"):Connect(function()
		local down = button.GuiState == Enum.GuiState.Press
		local name = if down then "press" else "rest"
		motion.tween(button, name, { Position = if down then rest + sink else rest })
		if icon and iconRest then
			motion.tween(icon, name, { Position = if down then iconRest + sink else iconRest })
		end
	end)

	-- The Auto tag: a gold paper chit at the button's corner while an autoTrain pass is owned.
	local tag = Instance.new("TextLabel")
	tag.Name, tag.Visible, tag.ZIndex = "AutoTrain", false, button.ZIndex + 3
	tag.AnchorPoint, tag.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.9, 0.05) -- device-check: ignore (pinned to the button's corner)
	tag.AutomaticSize, tag.Size = Enum.AutomaticSize.XY, UDim2.fromScale(0, 0)
	tag.BackgroundColor3, tag.Rotation = hex("premium"), -6
	tag.TextColor3 = Color3.fromHex(Theme.textOn(Theme.base, "premium"))
	tag.FontFace = Theme.font("label", Font, Enum)
	tag.TextSize = Theme.size("label", Device.read().smallScreen)
	local corner, pad, rim =
		Instance.new("UICorner"), Instance.new("UIPadding"), Instance.new("UIStroke")
	corner.CornerRadius, corner.Parent = UDim.new(0, Theme.radius.small), tag
	local inset = UDim.new(0, Theme.radius.small)
	pad.PaddingLeft, pad.PaddingRight, pad.Parent = inset, inset, tag
	rim.Color, rim.Thickness = hex("ink"), Theme.stroke.regular
	rim.ApplyStrokeMode, rim.Parent = Enum.ApplyStrokeMode.Border, tag
	tag.Parent = wrap
	local function owns(id: number): boolean
		for try = 1, 3 do -- a failed lookup retries, then reads as not owned (display only)
			local ok, yes = pcall(
				MarketplaceService.UserOwnsGamePassAsync,
				MarketplaceService,
				player.UserId,
				id
			)
			if ok then
				return yes == true
			end
			task.wait(2 * try)
		end
		return false
	end
	local function auto()
		local text = TrainPower.autoText(TrainPower.autoTaps(o.config.monetization.passes, owns))
		tag.Text, tag.Visible = text, text ~= ""
	end
	task.spawn(auto)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who, _, bought)
		if who == player and bought then
			task.spawn(auto)
		end
	end)

	-- What one tap pays now, under the word Train (Persia, 12-27: "should be able to see the
	-- breeze gained per click"). The server's PerTap attribute has every multiplier in it.
	local rate = Instance.new("TextLabel")
	rate.Name, rate.BackgroundTransparency, rate.ZIndex = "PerTap", 1, button.ZIndex + 1
	rate.AnchorPoint, rate.Size = Vector2.new(0.5, 0), UDim2.fromScale(1, 0.3)
	rate.Position = UDim2.fromScale(0.5, 1) -- device-check: ignore (in the button's bottom inset)
	rate.FontFace = Theme.font("label", Font, Enum)
	rate.TextSize = Theme.size("label", Device.read().smallScreen)
	rate.TextColor3 = hex("chalk")
	-- The word Train moves up to make room. A GuiObject obeys only one UIPadding, so this
	-- reuses the button's own (its left inset clears the medallion) when it has one.
	local lift = button:FindFirstChildOfClass("UIPadding") or Instance.new("UIPadding")
	lift.PaddingBottom, lift.Parent = UDim.new(0.3, 0), button
	rate.Parent = button
	local function perTap()
		local value = player:GetAttribute("PerTap")
		rate.Visible = type(value) == "number" and value > 0
		rate.Text = TrainPower.rateText(value, o.config.train.currency, Rules.abbreviate)
	end
	player:GetAttributeChangedSignal("PerTap"):Connect(perTap)
	perTap()

	-- The Breeze burst: every confirmed gain flies paper bits from Train into the counter.
	local tapped, burst = -math.huge, -math.huge
	button.Activated:Connect(function()
		tapped = os.clock()
	end)
	task.spawn(function()
		local value = player:WaitForChild("leaderstats"):WaitForChild(o.config.train.currency)
		local stat = value :: any
		local last = stat.Value
		stat.Changed:Connect(function(now: number)
			local gain, clock = now - last, os.clock()
			last = now
			local n = TrainPower.burst(gain, burst, clock)
			if n > 0 and o.counter then
				burst = clock
				fx.coins(
					fx.centre(button),
					fx.centre(o.counter),
					{ count = n, disc = Theme.base.sky }
				)
			end
			if gain > 0 and tag.Visible and clock - tapped > TrainPower.AUTO_IDLE then
				motion.scale(tag, "pulse") -- Auto Train's hands-free gain
			end
		end)
	end)
end

return table.freeze(TrainCharge)
