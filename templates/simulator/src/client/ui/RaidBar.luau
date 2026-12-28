--!strict
-- The Patchwork raid's boss bar (#1189, #1175, #1756 A3): a paper card naming the Sovereign
-- under a steps row (Shields -> Gears -> Core, the done steps ticked, the current one lit)
-- over its health (RaidSync's shields left) with phase seams, a lagging ghost fill, a white
-- flash per broken shield, a clock chip that turns red in the last 30 s, and `bar.party`
-- (RaidParty's strip). Built once; bar.set(state) only retextures, bar.clock(left) ticks
-- between syncs.
local RaidBar = {}

RaidBar.TINT = { "close", "accent", "premium" } -- the fill's token per phase: angrier as it falls
RaidBar.GHOST = 1.2 -- Hz of the ghost fill's spring, slower than the fill's, so damage lingers

function RaidBar.mount(d: any)
	local rbx, Theme, tokens, Hud, motion, phases =
		d.rbx, d.Theme, d.tokens, d.Hud, d.motion, d.phases
	local UDim2, hex = rbx.UDim2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function round(gui: any, r: number, edge: number?): any -- corners, and an ink edge
		new("UICorner", { CornerRadius = rbx.UDim.new(0, r) }, gui)
		return edge and new("UIStroke", { Color = hex(tokens.ink), Thickness = edge }, gui)
	end
	local function text(role: string, props: { [string]: any }, parent: any): any
		props.BackgroundTransparency = 1
		props.FontFace, props.TextSize =
			Theme.font(role, rbx.Font, rbx.Enum), Theme.size(role, d.phone)
		props.TextTruncate = rbx.Enum.TextTruncate.AtEnd
		return new("TextLabel", props, parent)
	end
	local root =
		new("Frame", { Name = "RaidBar", BackgroundTransparency = 1, Visible = false }, d.layer)
	d.Fit.apply(root, d.slot)
	local card -- a cream card on the kraft sheet peeking 5 px under it, as every paper surface
	for i, tone in { "kraft", "paper" } do
		card = new(
			"Frame",
			{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex(tokens[tone]) },
			root
		)
		card.Position = UDim2.fromOffset(0, if i == 1 then 5 else 0) -- device-check: ignore (the sheet's drop)
		round(card, Theme.radius.large, if i == 2 then Theme.stroke.regular else nil)
	end
	local pad = new("UIPadding", {}, card)
	for _, side in { "Left", "Right", "Top", "Bottom" } do
		pad["Padding" .. side] = rbx.UDim.new(0.05, 0)
	end
	-- Row 0: the phase steps — a chip each; once a phase is done its tick takes the word's
	-- place (the 14 pt word fills the chip; they can't share it).
	local steps = {}
	for i, phase in phases.ORDER do
		local chip = new("Frame", {
			Name = `Step{i}`,
			Position = UDim2.fromScale((i - 1) * 0.34, 0), -- device-check: ignore (a step in the row)
			Size = UDim2.fromScale(0.32, 0.13),
			BackgroundColor3 = hex(tokens.kraft),
		}, card)
		local edge = round(chip, Theme.radius.small, Theme.stroke.regular)
		local name = text("label", {
			Size = UDim2.fromScale(1, 1),
			Text = Hud.TEXT.steps[phase],
			TextColor3 = hex(Theme.textOn(tokens, "kraft")),
		}, chip)
		-- a hand-drawn tick: two ink strokes centred on the chip
		local t1 = new("Frame", {
			Name = "Tick1",
			AnchorPoint = rbx.Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.41, 0.55), -- device-check: ignore (a tick stroke in the chip)
			Size = UDim2.fromScale(0.2, 0.14),
			Rotation = 40,
			BackgroundColor3 = hex(tokens.ink),
			BorderSizePixel = 0,
			Visible = false,
		}, chip)
		local t2 = new("Frame", {
			Name = "Tick2",
			AnchorPoint = rbx.Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.59, 0.47), -- device-check: ignore (a tick stroke in the chip)
			Size = UDim2.fromScale(0.32, 0.14),
			Rotation = -50,
			BackgroundColor3 = hex(tokens.ink),
			BorderSizePixel = 0,
			Visible = false,
		}, chip)
		steps[i] = { chip = chip, edge = edge, name = name, tick = { t1, t2 } }
	end
	-- Row 1: the boss's name, the clock chip on the right.
	text("label", {
		Position = UDim2.fromScale(0, 0.16), -- device-check: ignore (a row inside the slot-placed card)
		Size = UDim2.fromScale(0.72, 0.19),
		Text = Hud.TEXT.boss,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
	}, card)
	local chip = new("Frame", {
		AnchorPoint = rbx.Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0.16), -- device-check: ignore (the chip's corner of the card)
		Size = UDim2.fromScale(0.25, 0.19),
		BackgroundColor3 = hex(tokens.ink),
	}, card)
	round(chip, Theme.radius.small)
	local clock =
		text("number", { Size = UDim2.fromScale(1, 1), TextColor3 = hex(tokens.chalk) }, chip)
	-- Row 2: the health bar — an ink track, the ghost, the fill, the seams, the flash, the count.
	local track = new("Frame", {
		Name = "Track",
		Position = UDim2.fromScale(0, 0.38), -- device-check: ignore (a row inside the slot-placed card)
		Size = UDim2.fromScale(1, 0.32),
		BackgroundColor3 = hex(tokens.ink),
		ClipsDescendants = true,
	}, card)
	round(track, Theme.radius.small, Theme.stroke.hairline)
	local function fillBar(colour: string, z: number, hz: number?): (any, any) -- and its spring
		local f =
			new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex(colour) }, track)
		f.ZIndex = z
		round(f, Theme.radius.small)
		return f,
			motion.spring(1, function(x: number)
				f.Size = UDim2.fromScale(math.clamp(x, 0, 1), 1)
			end, nil, hz)
	end
	local ghost, ghostSpring = fillBar(tokens.chalk, 2, RaidBar.GHOST)
	local fill, fillSpring = fillBar(tokens.close, 3)
	ghost.BackgroundTransparency = 0.45
	local K = rbx.NumberSequenceKeypoint -- a paper shine across the top of the fill
	new("UIGradient", {
		Rotation = 90,
		Transparency = rbx.NumberSequence.new({ K.new(0, 0), K.new(0.45, 0.1), K.new(1, 0.35) }),
	}, fill)
	for _, x in Hud.markers() do
		new("Frame", {
			AnchorPoint = rbx.Vector2.new(0.5, 0),
			Position = UDim2.fromScale(x, 0), -- device-check: ignore (a phase seam along the bar)
			Size = UDim2.new(0, Theme.stroke.regular, 1, 0),
			BackgroundColor3 = hex(tokens.ink),
			BorderSizePixel = 0,
			ZIndex = 4,
		}, track)
	end
	local flash = fillBar(tokens.chalk, 5)
	flash.BackgroundTransparency = 1
	local count =
		text("label", { Size = UDim2.fromScale(1, 1), TextColor3 = hex(tokens.chalk) }, track)
	count.ZIndex = 6
	new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, count)
	-- Row 3: the party's strip, filled by client/ui/RaidParty.
	local party = new("Frame", {
		Position = UDim2.fromScale(0, 0.73), -- device-check: ignore (a row inside the slot-placed card)
		Size = UDim2.fromScale(1, 0.27),
		BackgroundTransparency = 1,
	}, card)
	local bar, last, shown = { party = party }, nil :: any, false
	function bar.clock(left: number)
		local t, urgent = Hud.clock(left)
		clock.Text = t
		chip.BackgroundColor3 = hex(if urgent then tokens.close else tokens.ink)
	end
	function bar.set(state: any)
		local on = state ~= nil
			and state.phase == "on"
			and not state.result
			and (state.total or 0) > 0
		if on ~= shown then
			shown = on
			if on then
				root.Visible = true
				motion.open(root)
				fillSpring.snap(Hud.health(state))
				ghostSpring.snap(Hud.health(state))
			else
				motion.close(root, function()
					root.Visible = shown
				end)
			end
		end
		if not on then
			last = state
			return
		end
		local step = state.step or "shields"
		local cur = table.find(phases.ORDER, step) or 1
		for i, s in steps do
			local done, lit = i < cur, i == cur
			for _, t in s.tick do
				t.Visible = done
			end
			s.name.Visible = not done -- a done step's tick takes the word's place
			s.edge.Transparency = if lit then 0 else 1
			s.name.TextTransparency = if i > cur then 0.45 else 0
			local tone = if done then "accent" elseif lit then "paper" else "kraft"
			s.chip.BackgroundColor3 = hex(tokens[tone])
			s.name.TextColor3 = hex(Theme.textOn(tokens, tone))
		end
		local hp = Hud.health(state)
		fill.BackgroundColor3 = hex(tokens[RaidBar.TINT[Hud.phase(hp)]])
		count.Text = string.format(Hud.TEXT.shields, state.shields or 0, state.total or 0)
		fillSpring.set(hp)
		ghostSpring.set(hp)
		if Hud.hits(last, state) > 0 then -- a shield broke: flash white, bump the count
			flash.BackgroundTransparency = 0.15
			motion.tween(flash, "rise", { BackgroundTransparency = 1 })
			motion.scale(count, "pulse")
		end
		bar.clock(state.left or 0)
		last = state
	end
	return bar
end

return RaidBar
