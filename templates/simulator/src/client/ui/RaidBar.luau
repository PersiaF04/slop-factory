--!strict
-- The Patchwork raid's phase bar (#1189, #1175, #1756 A3): a paper card naming the Iron
-- Sovereign under a steps row (Shields -> Gears -> Core, the done steps ticked, the current
-- one lit). The progress row tracks the phase: the shields' health bar with a lagging ghost
-- and a white flash per break, the gears' three cannon gauges, or the core's HP with its
-- "Dive through the rings!" prompt. While a beam will sweep the raider's angle within WARN
-- seconds, a red arc hugs the screen edge it approaches from; while carrying a gear-core the
-- party strip steps aside for the carry banner. Built once; bar.set(state) only retextures,
-- bar.clock(left) ticks between syncs.
local RaidBar = {}

RaidBar.TINT = { "close", "accent", "premium" } -- the fill's token per phase: angrier as it falls
RaidBar.GHOST = 1.2 -- Hz of the ghost fill's spring, slower than the fill's, so damage lingers
RaidBar.WARN = 1 -- seconds before a beam sweep the screen-edge arc warns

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
	-- Row 0: the phase steps — a chip each, ticked when done, lit while it runs.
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
		-- a hand-drawn tick: two ink strokes centred on the chip, replacing the word once
		-- the phase is behind the raid (the 14 pt word fills the chip; they can't share it)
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
	-- Row 2: the phase's own progress — the shields' health, the gears' gauges, the core's HP.
	local progress = new("Frame", {
		Position = UDim2.fromScale(0, 0.38), -- device-check: ignore (a row inside the slot-placed card)
		Size = UDim2.fromScale(1, 0.32),
		BackgroundTransparency = 1,
	}, card)
	-- the health / core track — an ink track, the ghost, the fill, the seams, the flash, the count
	local track = new("Frame", {
		Name = "Track",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = hex(tokens.ink),
		ClipsDescendants = true,
	}, progress)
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
	local seams = {}
	for _, x in Hud.markers() do
		seams[#seams + 1] = new("Frame", {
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
	-- the gears' cannon gauges: a paper cell each — "n/3" in ink on the paper, the fill an
	-- accent bar inset 2 px inside a small ink track (never a sliver against the cell's edge)
	local gears = new("Frame", {
		Name = "Gears",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, progress)
	local stacked = d.stacked == true
	local gauges = {}
	for c = 1, phases.CANNONS do
		local g = new("Frame", {
			Name = `Gauge{c}`,
			Position = UDim2.fromScale((c - 1) * 0.34, 0), -- device-check: ignore (a gauge in the row)
			Size = UDim2.fromScale(0.32, 1),
			BackgroundColor3 = hex(tokens.paper),
		}, gears)
		round(g, Theme.radius.small, Theme.stroke.hairline)
		local gtext = text("label", {
			Position = UDim2.fromScale(if stacked then 0 else 0.04, 0), -- device-check: ignore (the count in the cell)
			Size = UDim2.fromScale(if stacked then 1 else 0.38, if stacked then 0.56 else 1),
			TextColor3 = hex(Theme.textOn(tokens, "paper")),
		}, g)
		local gtrack = new("Frame", {
			Name = "Track",
			Position = if stacked
				then UDim2.fromScale(0.07, 0.66) -- device-check: ignore (the track under the count)
				else UDim2.fromScale(0.46, 0.34), -- device-check: ignore (the track beside the count)
			Size = UDim2.fromScale(if stacked then 0.86 else 0.5, if stacked then 0.28 else 0.32),
			BackgroundColor3 = hex(tokens.ink),
			ClipsDescendants = true,
		}, g)
		round(gtrack, Theme.radius.small)
		local inset = new("UIPadding", {}, gtrack) -- the fill's 2 px margin on every side
		for _, side in { "Left", "Right", "Top", "Bottom" } do
			inset["Padding" .. side] = rbx.UDim.new(0, 2)
		end
		local gfill = new(
			"Frame",
			{ Size = UDim2.fromScale(0, 1), BackgroundColor3 = hex(tokens.accent) },
			gtrack
		)
		round(gfill, Theme.radius.small)
		gauges[c] = { fill = gfill, text = gtext }
	end
	-- Row 3: the party's strip, filled by client/ui/RaidParty; it steps aside for the carry
	-- banner and for the core's dive chip (each phase's one urgent thing takes the zone).
	local party = new("Frame", {
		Position = UDim2.fromScale(0, 0.73), -- device-check: ignore (a row inside the slot-placed card)
		Size = UDim2.fromScale(1, 0.27),
		BackgroundTransparency = 1,
	}, card)
	-- the dive prompt: an accent chip at the card's foot, ink text — accent-on-paper failed
	-- contrast, and a floating line left the card's bottom third dead while it ran
	local prompt = new("Frame", {
		Name = "Prompt",
		AnchorPoint = rbx.Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.73), -- device-check: ignore (the chip over the strip)
		Size = UDim2.new(0.92, 0, 0, 30),
		BackgroundColor3 = hex(tokens.accent),
		Visible = false,
		ZIndex = 7,
	}, card)
	round(prompt, Theme.radius.small, Theme.stroke.regular)
	text("label", {
		Size = UDim2.fromScale(1, 1),
		Text = Hud.TEXT.dive,
		TextColor3 = hex(Theme.textOn(tokens, "accent")),
		ZIndex = 8,
	}, prompt)
	-- the carry banner: an accent chip over the party strip while a core is in hand — hauling it
	-- is the only thing that matters, and it costs walk speed, so the banner says both lines.
	local carry = new("Frame", {
		Name = "Carry",
		AnchorPoint = rbx.Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.71), -- device-check: ignore (the banner over the strip)
		Size = UDim2.new(0.92, 0, 0, 36),
		BackgroundColor3 = hex(tokens.accent),
		Visible = false,
		ZIndex = 7,
	}, card)
	round(carry, Theme.radius.small, Theme.stroke.regular)
	text("label", {
		Size = UDim2.fromScale(1, 0.5),
		Text = Hud.TEXT.carry,
		TextColor3 = hex(Theme.textOn(tokens, "accent")),
	}, carry).ZIndex =
		8
	text("label", {
		Position = UDim2.fromScale(0, 0.5), -- device-check: ignore (the banner's second line)
		Size = UDim2.fromScale(1, 0.5),
		Text = Hud.TEXT.slow,
		TextColor3 = hex(Theme.textOn(tokens, "accent")),
	}, carry).ZIndex =
		8
	-- the beam arcs: red paper arcs hugging the screen edges, on the layer not the card, so they
	-- sit at the screen's rim whichever edge the sweep rolls in from
	local arcs = {}
	for side, x in { left = 0, right = 1 } do
		arcs[side] = new("Frame", {
			Name = `BeamArc{side}`,
			AnchorPoint = rbx.Vector2.new(x, 0.5),
			Position = UDim2.new(x, if x == 0 then -10 else 10, 0.5, 0), -- device-check: ignore (the arc hugs the rim)
			Size = UDim2.new(0, 22, 0.55, 0),
			BackgroundColor3 = hex(tokens.close),
			BackgroundTransparency = 0.3,
			Visible = false,
			ZIndex = 8,
		}, d.layer)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, 11) }, arcs[side])
	end
	local bar, last, shown = { party = party }, nil :: any, false
	-- Which screen edge a beam will reach `angle` from within WARN seconds, or nil: a beam already
	-- on the raider is no warning, and none arrives later. The beam chasing the angle sweeps in
	-- from behind it — the left rim; a steeper offset (a raider running into one) reads right.
	local function warnSide(state: any): string?
		if state.step ~= "gears" then
			return nil
		end
		local a = state.angle or (d.angle and d.angle())
		if type(a) ~= "number" then
			return nil -- no bearing yet (off the deck, or the fortress isn't streamed in)
		end
		local players = state.players or 1
		local t = if state.stepAt
			then (if d.now then d.now() else 0) - state.stepAt
			else state.stepT or 0
		if phases.swept(a, players, t) or not phases.swept(a, players, t + RaidBar.WARN) then
			return nil
		end
		local n = phases.beams(players)
		for b = 1, n do
			local hit = math.abs((a - phases.beam(b, n, t + RaidBar.WARN) + 180) % 360 - 180)
			if hit <= phases.BEAM_WIDTH / 2 then
				local off = (phases.beam(b, n, t) - a + 540) % 360 - 180
				return if off < 0 then "left" else "right"
			end
		end
		return nil
	end
	local function warn(state: any)
		local side = shown and warnSide(state) or nil
		arcs.left.Visible, arcs.right.Visible = side == "left", side == "right"
	end
	function bar.clock(left: number)
		local t, urgent = Hud.clock(left)
		clock.Text = t
		chip.BackgroundColor3 = hex(if urgent then tokens.close else tokens.ink)
		warn(last or {})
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
			warn({})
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
		track.Visible, gears.Visible = step ~= "gears", step == "gears"
		prompt.Visible = step == "core"
		if step == "gears" then
			local g, need = state.gears or {}, phases.cores(state.players or 1)
			for c, gauge in gauges do
				local n = g.loaded and g.loaded[c] or 0
				gauge.fill.Size = UDim2.fromScale(math.clamp(n / need, 0, 1), 1)
				gauge.text.Text = string.format(Hud.TEXT.shields, n, need)
			end
		else
			local hp = if step == "core" and state.core
				then math.clamp((state.core.hp or 0) / math.max(state.core.max or 1, 1), 0, 1)
				else Hud.health(state)
			for _, s in seams do
				s.Visible = step == "shields"
			end
			fill.BackgroundColor3 =
				hex(if step == "core" then tokens.premium else tokens[RaidBar.TINT[Hud.phase(hp)]])
			count.Text = if step == "core" and state.core
				then string.format(Hud.TEXT.core, state.core.hp or 0, state.core.max or 0)
				else string.format(Hud.TEXT.shields, state.shields or 0, state.total or 0)
			fillSpring.set(hp)
			ghostSpring.set(hp)
			if step == "shields" and Hud.hits(last, state) > 0 then -- a shield broke: flash and bump
				flash.BackgroundTransparency = 0.15
				motion.tween(flash, "rise", { BackgroundTransparency = 1 })
				motion.scale(count, "pulse")
			end
		end
		local carrying = step == "gears" and state.gears ~= nil and state.gears.carrying == true
		carry.Visible = carrying
		party.Visible = not carrying and step ~= "core" -- the dive chip borrows the strip too
		last = state -- before the clock tick, so warnSide sees this sync, not the last one
		bar.clock(state.left or 0)
	end
	return bar
end

return RaidBar
