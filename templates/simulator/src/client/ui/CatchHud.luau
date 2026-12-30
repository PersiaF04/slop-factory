--!strict
-- CatchHud (#1756 S3, #1794): Starfall Catch's in-round HUD on the `mgCatch` strip, drawing
-- the `hud` field of the minigame Sync (shared/Starfall's Hud type — every number is the
-- server's). The timer chip pulses in the last 5s (through Motion; skipped when gated), the
-- score counts up when it rises, the chain row shows "Chain 12 ×2.5" only while a chain is
-- alive (hidden at 0, never "Chain 0"), and a storm-shard chip shows while stunned with the
-- chain badge greyed. Ink text sits on opaque paper chips so TextInk keeps the dark look.
--
--   local hud = CatchHud.mount({ rbx, theme, Fit, slot, layer, motion, delay, fmt, phone })
--   hud.render(sync.hud) -- nil hides the strip
local CatchHud = {}

CatchHud.TEXT = table.freeze({
	chain = "Chain %d",
	mult = "×%g",
	stunned = "Stunned!",
	caught = "★ %d",
	time = "%d:%02d",
})

local COUNT_STEPS, PULSE_AT = 10, 5 -- score count-up steps; the timer pulses in the last 5 s

function CatchHud.mount(d: any)
	local rbx, Theme, motion, text = d.rbx, d.theme, d.motion, CatchHud.TEXT
	local t = Theme.base
	local UDim2 = rbx.UDim2 -- device-check: ignore (chips inside the slot-placed strip)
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
	-- A label in dark ink on an opaque fill (TextInk keeps it; never TextScaled, >=14 on phone).
	local function label(parent: any, props: { [string]: any }, role: string?): any
		local l = new("TextLabel", props, parent)
		l.BackgroundTransparency, l.TextColor3 = 1, hex("ink")
		l.TextStrokeTransparency = 1
		l.FontFace = Theme.font(role or "label", rbx.Font, rbx.Enum)
		l.TextSize = Theme.size(role or "label", d.phone)
		new("UITextSizeConstraint", { MinTextSize = 14 }, l)
		return l
	end
	-- An opaque kit chip: the light fill TextInk needs, with the same ink rim as the
	-- event chips. Coloured chips override their label colour after they are built.
	local function chip(parent: any, props: { [string]: any }, fill: string?): any
		local c = new("Frame", props, parent)
		c.BackgroundColor3, c.BackgroundTransparency = hex(fill or "paper"), 0
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, c)
		new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, c)
		return c
	end
	local function row(parent: any, order: number): any
		local f = new("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0.4, 0),
			LayoutOrder = order,
		}, parent)
		new("UIListLayout", {
			FillDirection = rbx.Enum.FillDirection.Horizontal,
			HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
			VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
			Padding = rbx.UDim.new(0, 6),
			SortOrder = rbx.Enum.SortOrder.LayoutOrder,
		}, f)
		return f
	end

	local root = new("Frame", { Name = "CatchHud", BackgroundTransparency = 1, Visible = false })
	d.Fit.apply(root, d.slot)
	root.Parent = d.layer

	-- Left chip: the big score over the caught/chain/multiplier line, packed tight.
	local leftChip = chip(root, {
		Name = "ScoreChip",
		AnchorPoint = rbx.Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5), -- device-check: ignore (chips inside the slot-placed strip)
		Size = UDim2.fromScale(0.42, 0.62),
	})
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Vertical,
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		Padding = rbx.UDim.new(0, 0),
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
	}, leftChip)
	local score =
		label(leftChip, { Name = "Score", LayoutOrder = 1, Size = UDim2.fromScale(1, 0.55) })
	score.TextSize = if d.phone then 30 else 40 -- the second-biggest text on screen
	local sub = row(leftChip, 2)
	sub.Name = "ChainRow"
	-- Fixed fractions: a label with no Size draws 0x0 and the three pile up on one spot.
	local caught = label(sub, { Name = "Caught", LayoutOrder = 1, Size = UDim2.fromScale(0.28, 1) })
	local chain = label(sub, { Name = "Chain", LayoutOrder = 2, Size = UDim2.fromScale(0.44, 1) })
	local mult = label(sub, { Name = "Mult", LayoutOrder = 3, Size = UDim2.fromScale(0.28, 1) })

	-- Right side: the stunned shard chip, then the round timer chip.
	local stunChip = chip(root, {
		Name = "Stunned",
		AnchorPoint = rbx.Vector2.new(1, 0.5),
		Position = UDim2.fromScale(0.82, 0.5), -- device-check: ignore (chips inside the slot-placed strip)
		Size = UDim2.fromScale(0.34, 0.62),
		Visible = false,
	}, "close")
	local stun = label(stunChip, { Name = "StunText", Size = UDim2.fromScale(1, 1) })
	stun.Text = text.stunned
	local timerChip = chip(root, {
		Name = "Timer",
		AnchorPoint = rbx.Vector2.new(1, 0.5),
		Position = UDim2.fromScale(0.985, 0.5), -- device-check: ignore (chips inside the slot-placed strip)
		Size = UDim2.fromScale(0.14, 0.62),
	}, "skyDeep")
	new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, timerChip) -- a round chip
	local timer = label(timerChip, { Name = "TimerText", Size = UDim2.fromScale(1, 1) })
	timer.TextColor3 = hex("chalk")

	local api: any = { root = root }
	local shown, lastMult = 0, 0
	function api.render(hud: any)
		if hud == nil then
			root.Visible = false
			return
		end
		root.Visible = true
		local target = hud.score or 0
		if target > shown and motion.enabled() then
			local base, i = shown, 0
			local function tick()
				i += 1
				shown = math.floor(base + (target - base) * i / COUNT_STEPS + 0.5)
				score.Text = d.fmt(shown)
				if i < COUNT_STEPS then
					d.delay(0.05, tick)
				end
			end
			tick()
		else
			shown = target
			score.Text = d.fmt(target)
		end
		caught.Text = string.format(text.caught, hud.caught or 0)
		local chained = (hud.chain or 0) > 0
		chain.Visible, mult.Visible = chained, chained
		if chained then
			chain.Text = string.format(text.chain, hud.chain)
			mult.Text = string.format(text.mult, hud.mult or 1)
		end
		local stunned = hud.stunned == true
		stunChip.Visible = stunned
		chain.TextTransparency = if stunned then 0.55 else 0
		mult.TextTransparency = if stunned then 0.55 else 0
		if chained and (hud.mult or 1) > lastMult and motion.enabled() then
			motion.scale(mult, "pulse") -- the multiplier stepped up
		end
		lastMult = hud.mult or 0
		local secs = math.max(0, math.ceil(hud.left or 0))
		timer.Text = string.format(text.time, secs // 60, secs % 60)
		if secs <= PULSE_AT and motion.enabled() then
			motion.scale(timerChip, "pulse")
		end
	end
	return api
end

return CatchHud
