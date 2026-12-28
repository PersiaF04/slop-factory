--!strict
-- RingHud (#1756 G3, #1815): Ring Rush's in-round HUD on the `mgRing` strip, drawing the
-- `hud` field of the minigame Sync (shared/RingCourse's Hud type — every number is the
-- server's). The clock chip turns warm under 5 s and pulses once a second under 3 s
-- (through Motion, skipped when gated), the combo chip bumps on each pass and tips off
-- with the UI `drop` preset on a break, and a Perfect! pop chip with `+Ns` floats below
-- the clock on inner passes. Ink text sits on opaque paper chips so TextInk keeps the
-- dark look; fills are paper, the warm colour is the theme accent — no purple.
--
--   local hud = RingHud.mount({ rbx, theme, S, Fit, slot, layer, motion, delay, phone })
--   hud.render(sync.hud) -- nil hides the strip

local RingHud = {}

RingHud.TEXT = table.freeze({
	clock = "%d:%04.1f",
	ring = "Ring %d/%d",
	combo = "×%d",
	perfect = "Perfect!",
	bonus = "+%gs",
})

local WARM_AT, PULSE_AT, POP_FOR = 5, 3, 0.9 -- clock warms, then pulses; the pop lingers 0.9 s

function RingHud.mount(d: any)
	local rbx, Theme, S, motion, text = d.rbx, d.theme, d.S, d.motion, RingHud.TEXT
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
	-- An opaque paper chip: the light fill TextInk needs to leave the ink alone.
	local function chip(parent: any, props: { [string]: any }): any
		local c = new("Frame", props, parent)
		c.BackgroundColor3, c.BackgroundTransparency = hex("paper"), 0
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, c)
		return c
	end

	local root = new("Frame", { Name = "RingHud", BackgroundTransparency = 1, Visible = false })
	d.Fit.apply(root, d.slot)
	root.Parent = d.layer

	-- Centre chip: the big clock over "Ring n/of", packed tight.
	local clockChip = chip(root, {
		Name = "ClockChip",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (chips inside the slot-placed strip)
		Size = UDim2.fromScale(0.3, 0.78),
	})
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Vertical,
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		Padding = rbx.UDim.new(0, 0),
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
	}, clockChip)
	local clockLabel =
		label(clockChip, { Name = "Clock", LayoutOrder = 1, Size = UDim2.fromScale(1, 0.58) })
	clockLabel.TextSize = if d.phone then 26 else 34 -- the biggest text in the strip
	local ringLabel =
		label(clockChip, { Name = "Ring", LayoutOrder = 2, Size = UDim2.fromScale(1, 0.4) })

	-- The combo chip right of the clock: accent ink on paper.
	local comboChip = chip(root, {
		Name = "ComboChip",
		AnchorPoint = rbx.Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.86, 0.5), -- device-check: ignore (chips inside the slot-placed strip)
		Size = UDim2.fromScale(0.12, 0.62),
	})
	local comboLabel =
		label(comboChip, { Name = "Combo", LayoutOrder = 1, Size = UDim2.fromScale(1, 1) })
	comboLabel.TextColor3 = hex("accent")

	-- The Perfect! pop: a small paper chip under the clock, "Perfect! +Ns", hidden until
	-- an inner pass; it lingers POP_FOR seconds on its own fill so the ink stays dark.
	local popChip = chip(root, {
		Name = "PopChip",
		AnchorPoint = rbx.Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 1.08), -- device-check: ignore (chips inside the slot-placed strip)
		Size = UDim2.fromScale(0.32, 0.24),
		Visible = false,
	})
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Horizontal,
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		Padding = rbx.UDim.new(0, 6),
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
	}, popChip)
	local perfect =
		label(popChip, { Name = "Perfect", LayoutOrder = 1, Size = UDim2.fromScale(0.5, 1) })
	local bonus =
		label(popChip, { Name = "Bonus", LayoutOrder = 2, Size = UDim2.fromScale(0.4, 1) })
	perfect.TextColor3, bonus.TextColor3 = hex("premium"), hex("premium")

	local api: any = { root = root }
	local lastCombo, lastPerfect, lastPulsed = 0, 0, -1

	-- A sync's `hud` field (nil hides the strip). The server owns every number.
	function api.render(state: any)
		if not state then
			root.Visible = false
			return
		end
		root.Visible = true
		local left = state.left or 0
		clockLabel.Text = string.format(text.clock, math.floor(left / 60), left % 60)
		clockLabel.TextColor3 = if left < WARM_AT then hex("accent") else hex("ink")
		local whole = math.floor(left)
		if left < PULSE_AT and left > 0 and motion.enabled() and lastPulsed ~= whole then
			lastPulsed = whole
			motion.scale(clockChip, "pulse")
		end
		ringLabel.Text = string.format(text.ring, state.ring or 0, state.of or 0)
		local combo = state.combo or 0
		comboLabel.Text = string.format(text.combo, math.max(1, combo))
		if combo > lastCombo then
			motion.scale(comboChip, "pulse") -- a pass bumps it
		elseif combo < lastCombo then
			comboChip.Rotation = -6 -- a break tips the chip off its pin
			motion.tween(comboChip, "drop", { Rotation = 0 })
		end
		lastCombo = combo
		local p = state.perfect or 0
		if p > lastPerfect then -- an inner pass: "Perfect! +1.75s" floats below the clock
			perfect.Text, bonus.Text = text.perfect, string.format(text.bonus, S.BONUS + S.PERFECT)
			popChip.Visible = true
			motion.scale(popChip, "burst")
			d.delay(POP_FOR, function()
				popChip.Visible = false
			end)
		end
		lastPerfect = p
	end

	return api
end

return RingHud
