--!strict
-- TangleDuelHud (#1756): the proximity duel's UI pass on the timing bar — a versus
-- chip a side (name plus a drain line for the window left to tap; mine holds where
-- I tapped), the centred countdown digit on the raceCount pattern, a win/lose burst
-- once on the end phase, and the shared ResultCard for player duels (guided practice
-- already cards through MinigameResult). client/TangleView drives it on TangleSync:
-- duel() on "start", tapped()/step() while open, result() once on "over".

local TangleDuelHud = {}

TangleDuelHud.TEXT = table.freeze({
	you = "You",
	coach = "Coach", -- the guided practice rival has no UserId
})

local FULL = 0.8 -- a drain line's width at a full window, as a share of its chip

function TangleDuelHud.mount(d: any)
	local rbx, Theme, text = d.rbx, d.theme, TangleDuelHud.TEXT
	local t, UDim2 = Theme.base, rbx.UDim2 -- device-check: ignore (inner layout inside the slots)
	local function hex(k: string): any
		return rbx.Color3.fromHex(t[k])
	end
	local function new(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local function label(parent: any, props: { [string]: any }, role: string?): any
		local l = new("TextLabel", props, parent)
		l.BackgroundTransparency, l.TextStrokeTransparency = 1, 1
		l.TextColor3 = props.TextColor3 or hex("ink")
		l.FontFace, l.TextSize =
			Theme.font(role or "label", rbx.Font, rbx.Enum), Theme.size(role or "label", d.phone)
		new("UITextSizeConstraint", { MinTextSize = 14 }, l)
		return l
	end

	-- A versus chip a side, floating over the bar's top edge like the judged-tap chip.
	local side = {}
	for _, s in
		{
			{ key = "me", name = "Me", x = 0.28, ax = 0, fill = "accent", align = "Left" },
			{ key = "rival", name = "Rival", x = 0.72, ax = 1, fill = "skyDeep", align = "Right" },
		}
	do
		local chip = new("Frame", {
			Name = s.name,
			AnchorPoint = rbx.Vector2.new(0.5, 1),
			Position = UDim2.fromScale(s.x, -0.14), -- device-check: ignore (floats over the bar)
			Size = UDim2.fromScale(0.44, 0.52),
			BackgroundColor3 = hex("paper"),
		}, d.bar)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, chip)
		new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, chip)
		local drain = new("Frame", {
			Name = "Drain",
			AnchorPoint = rbx.Vector2.new(s.ax, 0),
			Size = UDim2.fromScale(FULL, 0.16),
			Position = UDim2.fromScale(0.1 + s.ax * FULL, 0.68), -- device-check: ignore (inside the chip)
			BackgroundColor3 = hex(s.fill),
		}, chip)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, drain)
		side[s.key] = {
			chip = chip,
			drain = drain,
			name = label(chip, {
				Name = "Name",
				Size = UDim2.fromScale(FULL, 0.56),
				Position = UDim2.fromScale(0.1, 0.02), -- device-check: ignore (inside the chip)
				TextXAlignment = rbx.Enum.TextXAlignment[s.align],
			}),
		}
	end
	side.me.name.Text = text.you

	-- The countdown is the centred big digit, the raceCount pattern: accent on a bold
	-- ink stroke, TextScaled, KitTransient for the sweep, hidden between duels.
	local count = label(d.layer, {
		Name = "DuelCount",
		Visible = false,
		TextScaled = true,
		TextColor3 = hex("accent"),
	}, "heading")
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.bold }, count)
	local cap = count:FindFirstChildOfClass("UITextSizeConstraint")
	if cap then
		cap.MaxTextSize = Theme.size("heading", d.phone) * 3
	end
	count:SetAttribute("KitTransient", true)
	d.Fit.apply(count, d.countSlot)

	local api: any = { count = count, me = side.me, rival = side.rival }
	local window, guided, live, bursted = 1, false, false, false
	local held: number? = nil
	-- The chips are the bar's children: they hide with it. show() tracks the countdown.
	local function show(on: boolean)
		live, count.Visible = on, on
	end
	function api.duel(o: { rival: string?, window: number, guided: boolean? })
		window, held, guided, bursted = math.max(o.window, 0.1), nil, o.guided == true, false
		side.rival.name.Text = o.rival or text.coach
		side.me.drain.Size = UDim2.fromScale(FULL, 0.16) -- device-check: ignore (a drain's full share)
		side.rival.drain.Size = UDim2.fromScale(FULL, 0.16) -- device-check: ignore
		show(true)
	end
	function api.tapped()
		held = math.clamp(side.me.drain.Size.X.Scale / FULL, 0, 1)
	end
	function api.step(left: number)
		if not live then
			return
		end
		local frac = math.clamp(left / window, 0, 1)
		side.me.drain.Size = UDim2.fromScale(FULL * (held or frac), 0.16) -- device-check: ignore (drains with the window)
		side.rival.drain.Size = UDim2.fromScale(FULL * frac, 0.16) -- device-check: ignore
		count.Text = tostring(math.ceil(math.max(left, 0)))
		count.Visible = left > 0
	end
	function api.result(r: { won: boolean?, breeze: number? })
		if bursted then -- a stray second "over" never bursts or cards twice
			return
		end
		bursted = true
		if r.won ~= nil then
			d.burst(r.won, r.breeze or 0)
		end
		if not guided and d.card then
			d.card.play({
				outcome = if r.won == nil then "done" elseif r.won then "win" else "lose",
				score = if r.won then math.floor(r.breeze or 0) else 0,
				rewards = if r.won and (r.breeze or 0) > 0
					then { { currency = d.currency, amount = math.floor(r.breeze or 0) } }
					else {},
			}, d.intents)
		end
		api.clear()
	end
	function api.clear()
		show(false)
	end
	return api
end

return TangleDuelHud
