--!strict
-- The Patchwork raid's end card (#1189, #1175, #1756 A3): when RaidSync carries a result, a
-- paper card pops up under a tilted ribbon, green "Sovereign Unmasked!" or red "The Sovereign
-- Holds", with what the SERVER paid (or a nudge to join next time), a kraft "Practice" chip on
-- practice raids, one MVP row per phase — the phase medallion, the MVP's name, their stat in
-- the phase's own measure, your own row washed premium gold — and paper confetti on a win
-- (FxPool, 8 at most, none under reduced motion). Your stars, time, damage and session best
-- sit over the rows; `Bars` is the hidden seat for the party's contribution bars. Raid again /
-- Leave (`card.again`, `card.leave`, wired by the mount) or a RaidHud.CARD-second timeout close it.
--   local card = RaidCard.mount(d) -- rbx, Theme, tokens, Hud, motion, fx, Fit, slot, layer,
--   sky (the unscaled confetti layer), phone, stacked, win, hp, length, fmt, delay, focus,
--   phases, icon, shown; card.show(state) -> false while the raid runs; card.hide()
local RaidCard = {}

RaidCard.CONFETTI = 8
RaidCard.TILT = -4 -- degrees the ribbon leans, a hand-pasted strip

function RaidCard.mount(d: any)
	local rbx, Theme, tokens, Hud, motion = d.rbx, d.Theme, d.tokens, d.Hud, d.motion
	local UDim2, hex, mid = rbx.UDim2, rbx.Color3.fromHex, rbx.Vector2.new(0.5, 0.5)
	local function new(class: string, props: { [string]: any }, at: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = at
		return inst
	end
	local function paper(tone: string, props: { [string]: any }, at: any, edge: number?): any
		props.BackgroundColor3, props.AnchorPoint = hex(tokens[tone]), mid
		local f = new(if props.Text then "TextButton" else "Frame", props, at)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.large) }, f)
		if edge then
			new("UIStroke", { Color = hex(tokens.ink), Thickness = edge }, f)
		end
		return f
	end
	local function line(role: string, y: number, at: any): any
		return new("TextLabel", {
			AnchorPoint = mid,
			Position = UDim2.fromScale(0.5, y), -- device-check: ignore (a line inside the slot-placed card)
			Size = UDim2.new(0.92, 0, 0, Theme.size(role, d.phone) + 10),
			BackgroundTransparency = 1,
			FontFace = Theme.font(role, rbx.Font, rbx.Enum),
			TextSize = Theme.size(role, d.phone),
			TextWrapped = true,
			TextColor3 = hex(Theme.textOn(tokens, "paper")),
		}, at)
	end
	local root =
		new("Frame", { Name = "RaidCard", BackgroundTransparency = 1, Visible = false }, d.layer)
	d.Fit.apply(root, d.slot)
	new("UISizeConstraint", { MaxSize = rbx.Vector2.new(560, 420) }, root)
	local centre = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in the slot)
	paper("kraft", { Size = UDim2.fromScale(1, 1), Position = UDim2.new(0.5, 0, 0.5, 6) }, root) -- device-check: ignore (the sheet's drop)
	local full = UDim2.fromScale(1, 1)
	local card = paper("paper", { Size = full, Position = centre }, root, Theme.stroke.bold)
	local ribbon = paper("buy", {
		Size = UDim2.fromScale(0.8, 0.17),
		Position = UDim2.fromScale(0.5, 0.1), -- device-check: ignore (the ribbon across the card's top)
		Rotation = RaidCard.TILT,
	}, card, Theme.stroke.regular)
	local title = line("heading", 0.5, ribbon)
	local practice = paper("kraft", {
		Size = UDim2.new(0.26, 0, 0, 24),
		Position = UDim2.fromScale(0.85, 0.29), -- device-check: ignore (the chip under the ribbon)
		Visible = false,
	}, card, Theme.stroke.hairline)
	local practiceText = line("label", 0.5, practice)
	practiceText.Text = Hud.TEXT.practice
	local body = line("number", 0.29, card)
	local stars = line("heading", 0.29, card)
	stars.Position, stars.Size = UDim2.fromScale(0.15, 0.29), UDim2.new(0.28, 0, 0, 32) -- device-check: ignore (left of the pay)
	local stats = line("label", 0.39, card)
	if d.stacked then -- a narrow portrait card wraps the pay and the stats onto two lines
		body.Size, stats.Size = UDim2.new(0.92, 0, 0, 44), UDim2.new(0.92, 0, 0, 36)
	end
	local bars = new("Frame", { Name = "Bars", Visible = false }, card) -- the contribution bars' seat
	bars.Position, bars.Size = UDim2.fromScale(0.04, 0.45), UDim2.fromScale(0.92, 0.29) -- device-check: ignore (rows in the card)
	-- the MVP rows: one per phase — its medallion, the MVP's name, their stat in its
	-- measure (number first, the number role, on one line)
	local rows = {}
	for i = 1, 3 do
		local row = new("Frame", {
			AnchorPoint = mid,
			Position = UDim2.fromScale(0.5, 0.4 + i * 0.097), -- device-check: ignore (a row in the card)
			Size = UDim2.fromScale(0.9, 0.095),
			BackgroundTransparency = 1,
			Visible = false,
		}, card)
		local wash = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = hex(tokens.premium),
			BackgroundTransparency = 1,
		}, row)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, wash)
		local iconCell = new("Frame", {
			Name = "Medallion",
			Size = UDim2.new(0.16, 0, 0.8, 0),
			AnchorPoint = rbx.Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0.02, 0.5), -- device-check: ignore (the medallion's seat)
			BackgroundTransparency = 1,
		}, row)
		local name = line("label", 0.5, row)
		name.Position = UDim2.fromScale(0.36, 0.5) -- device-check: ignore (the MVP's name)
		name.Size = UDim2.fromScale(0.32, 1)
		name.TextXAlignment = rbx.Enum.TextXAlignment.Left
		local stat = line("number", 0.5, row)
		stat.Position = UDim2.fromScale(0.75, 0.5) -- device-check: ignore (the MVP's stat)
		stat.Size = UDim2.fromScale(0.46, 1)
		stat.TextWrapped = false -- "212 taps" is one line, never wrapped
		stat.TextXAlignment = rbx.Enum.TextXAlignment.Right
		rows[i] = {
			frame = row,
			wash = wash,
			icon = iconCell,
			name = name,
			stat = stat,
			shown = nil :: any,
		}
	end
	local function button(tone: string, x: number, text: string): any
		local b = paper(tone, {
			Size = UDim2.new(0.44, 0, 0, 48), -- a 44 pt touch target at least
			Position = UDim2.fromScale(x, 0.87), -- device-check: ignore (clear of the rows)
			Text = text,
			FontFace = Theme.font("label", rbx.Font, rbx.Enum),
			TextSize = Theme.size("label", d.phone),
			TextColor3 = hex(Theme.textOn(tokens, tone)),
		}, card, Theme.stroke.regular)
		motion.press(b)
		return b
	end
	local again = button("accent", 0.26, Hud.TEXT.again)
	local leave = button("skyDeep", 0.74, Hud.TEXT.leave)
	local best = 0 -- this session's best damage: RaidSync carries no saved one
	local shown, serial = false, 0
	local function hide()
		if shown then
			shown = false
			d.shown(false)
			motion.close(root, function()
				root.Visible = shown
			end)
		end
	end
	local function confetti()
		if not motion.enabled() then
			return -- reduced motion or Lite: no confetti, the card still says it was won
		end
		local from = d.fx.centre(ribbon) - d.sky.AbsolutePosition
		for i = 1, RaidCard.CONFETTI do
			local bit = d.fx.lease("image")
			if not bit then
				return -- the pool's budget is spent
			end
			local a = 2 * math.pi * (i / RaidCard.CONFETTI + math.random() * 0.08)
			bit.Image, bit.BackgroundTransparency, bit.AnchorPoint, bit.ZIndex = "", 0, mid, 40
			bit.BackgroundColor3 = hex(tokens[if i % 2 == 0 then "buy" else "premium"])
			bit.Size, bit.Rotation = UDim2.fromOffset(10, 14), math.random(0, 90) -- device-check: ignore (a confetti scrap)
			bit.Position, bit.Parent = UDim2.fromOffset(from.X, from.Y), d.sky -- device-check: ignore (the burst's start)
			local to = from + rbx.Vector2.new(math.cos(a), math.sin(a)) * (110 + math.random(0, 50))
			motion.tween(bit, "rise", { BackgroundTransparency = 1 })
			local goal = UDim2.fromOffset(to.X, to.Y) -- device-check: ignore (the burst's end)
			local out = motion.tween(bit, "rise", { Position = goal, Rotation = 270 })
			out.Completed:Once(function()
				d.fx.release(bit)
			end)
		end
	end
	local api = {}
	function api.show(state: any): boolean
		local look = Hud.card(state, d.win, d.fmt, d.phases)
		if not look then
			return false
		end
		title.Text, body.Text = look.title, look.body
		ribbon.BackgroundColor3 = hex(tokens[look.tone])
		title.TextColor3 = hex(Theme.textOn(tokens, look.tone))
		practice.Visible = look.practice == true
		local me = state.me
		local joined, damage = me ~= nil and me.taps > 0, if me then me.taps else 0
		stars.Visible, stats.Visible = joined, joined
		body.Size = UDim2.new(if joined then 0.42 else 0.92, 0, 0, body.Size.Y.Offset)
		if joined then
			local fresh
			best, fresh = Hud.best(best, damage)
			local lit = Hud.stars(state.result == "won", Hud.share(damage, state.total, d.hp))
			stars.Text = Hud.TEXT.star:rep(lit) .. Hud.TEXT.starDim:rep(3 - lit)
			local took = Hud.clock(Hud.took(state, d.length))
			local tail = if fresh
				then Hud.TEXT.newBest
				else string.format(Hud.TEXT.best, d.fmt(best))
			stats.Text = string.format(Hud.TEXT.stats, took, d.fmt(damage), tail)
		end
		local mvps = if d.phases then Hud.mvps(state, d.phases) else {}
		for i, row in rows do
			local m = mvps[i]
			if m and m ~= row.shown then
				if row.shown == nil or row.shown.phase ~= m.phase then
					row.icon:ClearAllChildren() -- a different phase: retire the old medallion
					local icon = d.icon and d.icon(row.icon, m.phase)
					if icon then
						icon.Size = UDim2.fromScale(1, 1)
					end
				end
				row.name.Text, row.stat.Text = m.name, m.stat
				row.wash.BackgroundTransparency = if m.me then 0.72 else 1
				row.shown = m
			end
			row.frame.Visible = m ~= nil
		end
		shown, root.Visible, serial = true, true, serial + 1
		motion.open(root)
		if look.tone == "buy" then
			confetti()
		end
		d.shown(true)
		d.focus(again)
		local mine = serial
		d.delay(Hud.CARD, function()
			if serial == mine then
				hide()
			end
		end)
		return true
	end
	api.hide, api.again, api.leave = hide, again, leave -- the mount wires Activated (Lune fakes have no events)
	return api
end

return RaidCard
