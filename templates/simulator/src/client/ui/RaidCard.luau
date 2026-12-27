--!strict
-- The Patchwork raid's end card (#1189, #1175): when RaidSync carries a result, a paper card
-- pops up under a tilted ribbon, green "Sovereign Unmasked!" or red "The Sovereign Holds",
-- with what the SERVER paid (or a nudge to join next time) and paper confetti on a win
-- (FxPool, 8 at most, none under reduced motion). OK (`card.ok`, wired by the mount) or a
-- RaidHud.CARD-second timeout closes it. Built once.
--   local card = RaidCard.mount(d) -- rbx, Theme, tokens, Hud, motion, fx, Fit, slot, layer,
--   phone, win, fmt, delay, focus; card.show(state) -> false while the raid runs; card.hide()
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
	local centre = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in the slot)
	paper("kraft", { Size = UDim2.fromScale(1, 1), Position = UDim2.new(0.5, 0, 0.5, 6) }, root) -- device-check: ignore (the sheet's drop)
	local full = UDim2.fromScale(1, 1)
	local card = paper("paper", { Size = full, Position = centre }, root, Theme.stroke.bold)
	local ribbon = paper("buy", {
		Size = UDim2.fromScale(1.06, 0.3),
		Position = UDim2.fromScale(0.5, 0.14), -- device-check: ignore (the ribbon across the card's top)
		Rotation = RaidCard.TILT,
	}, card, Theme.stroke.regular)
	local title = line("heading", 0.5, ribbon)
	local body = line("number", 0.52, card)
	local ok = paper("accent", {
		Size = UDim2.new(0.5, 0, 0, 48), -- a 44 pt touch target at least
		Position = UDim2.fromScale(0.5, 0.82), -- device-check: ignore (the button's row)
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
		local look = Hud.card(state, d.win, d.fmt)
		if not look then
			return false
		end
		title.Text, body.Text = look.title, look.body
		ribbon.BackgroundColor3 = hex(tokens[look.tone])
		title.TextColor3 = hex(Theme.textOn(tokens, look.tone))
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
