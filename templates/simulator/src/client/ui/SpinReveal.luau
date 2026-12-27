--!strict
-- The prize reveal (#1182, part of the #1175 UI upgrade): when the wheel lands, a paper card
-- pops over a turning sunburst in the winning wedge's colour, with a burst of paper confetti,
-- naming the prize the SERVER already paid. Collect closes it. Built once on the FX layer;
-- the sunburst turns on PreRender only while the card shows, and never under reduced motion.
--
--   local reveal = SpinReveal.mount(deps)
--   reveal.show({ title = "Jackpot", amount = "+1.2K Breeze", hue = "#f5c542", big = true }, collect)
local SpinReveal = {}

SpinReveal.RAYS = 12
SpinReveal.TURN = 24 -- degrees a second the sunburst turns
SpinReveal.CONFETTI = { small = 5, big = 8 } -- pieces a burst (FxPool caps it at 8)

export type Prize = { title: string, amount: string, hue: string, big: boolean }

function SpinReveal.mount(d: any)
	local rbx, Theme, tokens, motion = d.rbx, d.Theme, d.tokens, d.motion
	local UDim2, centre = rbx.UDim2, rbx.Vector2.new(0.5, 0.5)
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function middle(gui: any, w: number, h: number): any
		gui.AnchorPoint, gui.Size = centre, UDim2.fromScale(w, h)
		gui.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in the slot-placed overlay)
		return gui
	end
	local function corner(gui: any, r: number)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, r) }, gui)
	end
	local function stroke(gui: any, w: number)
		new("UIStroke", { Color = rbx.Color3.fromHex(tokens.ink), Thickness = w }, gui)
	end

	local scrim = new(
		"Frame",
		{ Name = "SpinReveal", BackgroundTransparency = 1, Visible = false, Active = true },
		d.layer
	)
	d.Fit.apply(scrim, d.slot)
	local stage = middle(new("Frame", { BackgroundTransparency = 1 }, scrim), 0.8, 0.8)
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, stage)
	new("UISizeConstraint", { MaxSize = rbx.Vector2.new(340, 340) }, stage)
	-- The sunburst: rays fading out from the middle, tinted with the winning wedge.
	local rays = middle(new("Frame", { BackgroundTransparency = 1 }, stage), 1.25, 1.25)
	local K = rbx.NumberSequenceKeypoint
	local fade = rbx.NumberSequence.new({ K.new(0, 1), K.new(1, 0.25) }) -- clear at the tip
	local beams = {}
	for i = 1, SpinReveal.RAYS do
		beams[i] = new("Frame", {
			Size = UDim2.fromScale(0.09, 0.5),
			AnchorPoint = rbx.Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (from the sunburst's centre)
			Rotation = (i - 1) * 360 / SpinReveal.RAYS,
			BorderSizePixel = 0,
		}, rays)
		new("UIGradient", { Transparency = fade, Rotation = 90 }, beams[i])
	end
	-- The card: cream paper on a kraft sheet, an ink edge, the prize word over its amount.
	local sheet = middle(
		new("Frame", { BackgroundColor3 = rbx.Color3.fromHex(tokens.kraft) }, stage),
		0.84,
		0.56
	)
	sheet.Position = UDim2.fromScale(0.5, 0.53) -- device-check: ignore (the sheet peeking under the card)
	corner(sheet, Theme.radius.large)
	local card = middle(
		new("Frame", { BackgroundColor3 = rbx.Color3.fromHex(tokens.paper) }, stage),
		0.84,
		0.56
	)
	corner(card, Theme.radius.large)
	stroke(card, Theme.stroke.bold)
	new("UIListLayout", {
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		Padding = rbx.UDim.new(0, 6),
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
	}, card)
	local function line(role: string, order: number): any
		return new("TextLabel", {
			Size = UDim2.new(1, -16, 0, Theme.size(role, d.phone) + 8),
			BackgroundTransparency = 1,
			FontFace = Theme.font(role, rbx.Font, rbx.Enum),
			TextSize = Theme.size(role, d.phone),
			TextColor3 = rbx.Color3.fromHex(Theme.textOn(tokens, "paper")),
			TextWrapped = true,
			LayoutOrder = order,
		}, card)
	end
	local title, amount = line("heading", 1), line("number", 2)
	local collect = new("TextButton", {
		Size = UDim2.new(0.7, 0, 0, 48), -- a 44 pt touch target at least
		BackgroundColor3 = rbx.Color3.fromHex(tokens.buy),
		Text = d.collect, -- from the string table
		FontFace = Theme.font("label", rbx.Font, rbx.Enum),
		TextSize = Theme.size("label", d.phone),
		TextColor3 = rbx.Color3.fromHex(Theme.textOn(tokens, "buy")),
		LayoutOrder = 3,
	}, card)
	corner(collect, Theme.radius.small)
	stroke(collect, Theme.stroke.regular)
	motion.press(collect)

	local stop: (() -> ())?, onCollect: (() -> ())? = nil, nil
	local function burst(n: number, hue: string)
		local from = d.fx.centre(card)
		for i = 1, n do
			local bit = d.fx.lease("image")
			if not bit then
				return -- the pool's budget is spent; the card still says what was won
			end
			local a, base =
				2 * math.pi * (i / n + math.random() * 0.1), from - d.layer.AbsolutePosition
			bit.Image, bit.BackgroundTransparency, bit.AnchorPoint = "", 0, centre
			bit.BackgroundColor3 = rbx.Color3.fromHex(if i % 2 == 0 then hue else tokens.premium)
			bit.Size, bit.Rotation, bit.ZIndex = UDim2.fromOffset(10, 14), math.random(0, 90), 40 -- device-check: ignore (a confetti scrap, not layout)
			bit.Position, bit.Parent = UDim2.fromOffset(base.X, base.Y), d.layer -- device-check: ignore (the burst's start)
			local to = base + rbx.Vector2.new(math.cos(a), math.sin(a)) * (120 + math.random(0, 60))
			local goal = UDim2.fromOffset(to.X, to.Y) -- device-check: ignore (the burst's end)
			local out = motion.tween(bit, "rise", { Position = goal, Rotation = 270 })
			motion.tween(bit, "rise", { BackgroundTransparency = 1 })
			if out then
				out.Completed:Once(function()
					d.fx.release(bit)
				end)
			end
		end
	end
	local reveal = {}
	function reveal.show(prize: Prize, done: () -> ())
		onCollect = done
		title.Text, amount.Text = prize.title, prize.amount
		for _, beam in beams do
			beam.BackgroundColor3 = rbx.Color3.fromHex(prize.hue)
		end
		scrim.Visible = true
		motion.open(card)
		motion.open(sheet)
		if motion.enabled() then
			motion.open(rays)
			burst(
				if prize.big then SpinReveal.CONFETTI.big else SpinReveal.CONFETTI.small,
				prize.hue
			)
			stop = stop
				or d.onStep(function(dt: number)
					rays.Rotation = (rays.Rotation + SpinReveal.TURN * dt) % 360
				end)
		end
		d.focus(collect)
	end
	collect.Activated:Connect(function()
		if stop then
			stop()
			stop = nil
		end
		motion.close(card, function()
			scrim.Visible = false
			local fn = onCollect
			onCollect = nil
			if fn then
				fn()
			end
		end)
	end)
	return reveal
end

return SpinReveal
