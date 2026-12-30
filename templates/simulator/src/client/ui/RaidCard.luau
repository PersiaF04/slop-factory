--!strict
-- The Patchwork raid's end card (#1189, #1175, #1756 A3): when RaidSync carries a result, a
-- paper card pops up under a tilted ribbon, green "Sovereign Unmasked!" or red "The Sovereign
-- Holds", with what the SERVER paid (or a nudge to join next time), a kraft "Practice" chip on
-- practice raids, one MVP row per phase — the phase medallion, the MVP's name, their stat in
-- the phase's own measure, your own row washed premium gold — and paper confetti on a win
-- (FxPool, 8 at most, none under reduced motion). OK (`card.ok`, wired by the mount) or a
-- RaidHud.CARD-second timeout closes it. Built once.
--   local card = RaidCard.mount(d) -- rbx, Theme, tokens, Hud, motion, fx, Fit, slot, layer,
--   phone, win, fmt, delay, focus, phases, icon; card.show(state) -> false while the raid runs;
--   card.hide()
local RaidCard = {}

RaidCard.CONFETTI = 8
RaidCard.TILT = -4 -- degrees the ribbon leans, a hand-pasted strip
-- The contribution bars' band (#2030), centre and height in card Scale, and OK's centre and
-- px height: the band ends above OK on every screen (tests/UiRaidCard.spec.luau).
RaidCard.BAND = table.freeze({ y = 0.575, h = 0.27 })
RaidCard.OK = table.freeze({ y = 0.83, px = 48 })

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
	local centre = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in the slot)
	paper("kraft", { Size = UDim2.fromScale(1, 1), Position = UDim2.new(0.5, 0, 0.5, 6) }, root) -- device-check: ignore (the sheet's drop)
	local full = UDim2.fromScale(1, 1)
	local card = paper("paper", { Size = full, Position = centre }, root, Theme.stroke.bold)
	local ribbon = paper("buy", {
		Size = UDim2.fromScale(1.06, 0.3),
		Position = UDim2.fromScale(0.5, 0.11), -- device-check: ignore (the ribbon across the card's top)
		Rotation = RaidCard.TILT,
	}, card, Theme.stroke.regular)
	local title = line("heading", 0.5, ribbon)
	local practice = paper("kraft", {
		Size = UDim2.new(0.4, 0, 0, 24),
		Position = UDim2.fromScale(0.5, 0.28), -- device-check: ignore (the chip under the ribbon)
		Visible = false,
	}, card, Theme.stroke.hairline)
	local practiceText = line("label", 0.5, practice)
	practiceText.Text = Hud.TEXT.practice
	local body = line("number", 0.38, card)
	-- the MVP rows: one per phase — its medallion, the MVP's name, their stat in its
	-- measure (number first, the number role, on one line)
	local rows = {}
	for i = 1, 3 do
		local row = new("Frame", {
			AnchorPoint = mid,
			Position = UDim2.fromScale(0.5, 0.375 + i * 0.105), -- device-check: ignore (a row in the card)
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
	-- The party contribution bars (#2030): one slim row per RaidHud.party entry — name, a bar
	-- of their share of the raid on a paper track, the percentage. Yours is premium, the rest
	-- sky. With MVP rows too, the band splits: side by side in landscape, stacked in portrait.
	local bars =
		new("Frame", { Name = "Bars", AnchorPoint = mid, BackgroundTransparency = 1 }, card)
	local barRows = {}
	for i = 1, Hud.PARTY do
		local row = new("Frame", {
			Name = `Bar{i}`,
			Size = UDim2.fromScale(1, 1 / Hud.PARTY),
			Position = UDim2.fromScale(0, (i - 1) / Hud.PARTY), -- device-check: ignore (a row in the band)
			BackgroundTransparency = 1,
		}, bars)
		local name = line("label", 0.5, row)
		name.Name, name.Size, name.TextWrapped = "Raider", UDim2.fromScale(0.3, 1), false
		name.Position = UDim2.fromScale(0.15, 0.5) -- device-check: ignore (the raider's name)
		name.TextXAlignment, name.TextTruncate =
			rbx.Enum.TextXAlignment.Left, rbx.Enum.TextTruncate.AtEnd
		local track = new("Frame", {
			Name = "Track",
			AnchorPoint = rbx.Vector2.new(0, 0.5),
			Size = UDim2.fromScale(0.48, 0.6),
			Position = UDim2.fromScale(0.32, 0.5), -- device-check: ignore (the bar's track)
			BackgroundColor3 = hex(tokens.paper),
		}, row)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, track)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.hairline }, track)
		local fill = new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1) }, track)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, fill)
		local pct = line("label", 0.5, row)
		pct.Name, pct.Size, pct.TextWrapped = "Share", UDim2.fromScale(0.18, 1), false
		pct.Position = UDim2.fromScale(0.91, 0.5) -- device-check: ignore (the percentage)
		pct.TextXAlignment = rbx.Enum.TextXAlignment.Right
		barRows[i] = { frame = row, name = name, fill = fill, pct = pct }
	end
	-- Places a frame in the card's band (centre x, y; size w, h in card Scale).
	local function band(f: any, x: number, y: number, w: number, h: number)
		f.Position, f.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h) -- device-check: ignore (inside the slot-placed card)
	end
	local ok = paper("accent", {
		Size = UDim2.new(0.5, 0, 0, 48), -- a 44 pt touch target at least (RaidCard.OK.px)
		Position = UDim2.fromScale(0.5, RaidCard.OK.y), -- device-check: ignore (12 px clear of the rows)
		Text = Hud.TEXT.ok,
		FontFace = Theme.font("label", rbx.Font, rbx.Enum),
		TextSize = Theme.size("label", d.phone),
		TextColor3 = hex(Theme.textOn(tokens, "accent")),
	}, card, Theme.stroke.regular)
	motion.press(ok)
	local shown, serial = false, 0
	local function hide()
		if shown then
			shown = false
			motion.close(root, function()
				root.Visible = shown
			end)
		end
	end
	local function confetti()
		if not motion.enabled() then
			return -- reduced motion or Lite: no confetti, the card still says it was won
		end
		local from = d.fx.centre(ribbon) - d.layer.AbsolutePosition
		for i = 1, RaidCard.CONFETTI do
			local bit = d.fx.lease("image")
			if not bit then
				return -- the pool's budget is spent
			end
			local a = 2 * math.pi * (i / RaidCard.CONFETTI + math.random() * 0.08)
			bit.Image, bit.BackgroundTransparency, bit.AnchorPoint, bit.ZIndex = "", 0, mid, 40
			bit.BackgroundColor3 = hex(tokens[if i % 2 == 0 then "buy" else "premium"])
			bit.Size, bit.Rotation = UDim2.fromOffset(10, 14), math.random(0, 90) -- device-check: ignore (a confetti scrap)
			bit.Position, bit.Parent = UDim2.fromOffset(from.X, from.Y), d.layer -- device-check: ignore (the burst's start)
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
		local mvps = if d.phases then Hud.mvps(state, d.phases) else {}
		local party = Hud.party(state.party, state.me)
		local split = #party > 0 and #mvps > 0
		local B = RaidCard.BAND
		band(bars, 0.5, B.y, 0.92, B.h)
		if split and d.stacked then
			band(bars, 0.5, 0.515, 0.92, 0.145)
		elseif split then
			band(bars, 0.27, B.y, 0.44, B.h)
		end
		bars.Visible = #party > 0
		for i, b in barRows do
			local m = party[i]
			b.frame.Visible = m ~= nil
			if m then
				local share = Hud.share(m.taps, state.total, d.hp)
				b.name.Text = m.name
				b.pct.Text = string.format(Hud.TEXT.share, math.floor(share * 100 + 0.5))
				b.fill.Size = UDim2.fromScale(share, 1)
				b.fill.BackgroundColor3 = hex(tokens[if m.me then "premium" else "sky"])
			end
		end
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
			local y = 0.375 + i * 0.105
			if split and d.stacked then
				band(row.frame, 0.5, 0.59 + i * 0.05, 0.9, 0.045)
			else
				band(row.frame, if split then 0.73 else 0.5, y, if split then 0.44 else 0.9, 0.095)
			end
		end
		shown, root.Visible, serial = true, true, serial + 1
		motion.open(root)
		if look.tone == "buy" then
			confetti()
		end
		d.focus(ok)
		local mine = serial
		d.delay(Hud.CARD, function()
			if serial == mine then
				hide()
			end
		end)
		return true
	end
	api.hide, api.ok = hide, ok -- the mount wires ok.Activated to hide (Lune fakes have no events)
	return api
end

return RaidCard
