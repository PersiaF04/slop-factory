--!strict
-- TangleInvite (#1756 T3, #1827): the incoming duel invite card on the mgInvite slot —
-- "N wants to duel", the inviter's rank tier chip, Accept / No thanks, and a countdown
-- ring draining INVITE_TTL seconds (the invite lapses with it). Taps fire the injected
-- `answer(fromId, yes)` intent; the client never decides — the server owns the match.
--   inv.offer({ fromId = 9, name = "Sky Ace", rating = 1120 }) / inv.clear()

local TangleInvite = {}

TangleInvite.TEXT = table.freeze({
	title = "%s wants to duel",
	accept = "Accept",
	decline = "No thanks",
})

function TangleInvite.mount(d: any)
	local rbx, Theme, S, text = d.rbx, d.theme, d.S, TangleInvite.TEXT
	local t, Vector2 = Theme.base, rbx.Vector2
	local UDim2 = rbx.UDim2 -- device-check: ignore (chips inside the slot-placed card)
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
	-- A label in dark ink (chalk on dark fills) on an opaque fill, so TextInk keeps it.
	local function label(parent: any, props: { [string]: any }, chalk: boolean?): any
		local l = new("TextLabel", props, parent)
		l.BackgroundTransparency, l.TextStrokeTransparency = 1, 1
		l.TextColor3 = hex(if chalk then "chalk" else "ink")
		l.FontFace = Theme.font("label", rbx.Font, rbx.Enum)
		l.TextSize = Theme.size("label", d.phone)
		new("UITextSizeConstraint", { MinTextSize = 14 }, l)
		return l
	end
	local function chip(
		parent: any,
		props: { [string]: any },
		fill: string,
		onTap: (() -> ())?
	): any
		local c = new("TextButton", props, parent)
		c.Text, c.AutoButtonColor = "", false
		c.BackgroundColor3, c.BackgroundTransparency = hex(fill), 0
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, c)
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, c)
		if onTap then
			c.Activated:Connect(onTap)
		end
		return c
	end

	local card = new("Frame", {
		Name = "TangleInvite",
		BackgroundTransparency = 0,
		BackgroundColor3 = hex("paper"),
		Visible = false,
	})
	d.Fit.apply(card, d.slot)
	card.Parent = d.layer
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.large) }, card)
	local ring = d.ring(card)
	local title = label(card, {
		Name = "Title",
		Size = UDim2.fromScale(0.66, 0.3),
		Position = UDim2.fromScale(0.17, 0.14), -- device-check: ignore (rows inside the slot-placed card)
	})
	local tierChip = chip(card, {
		Name = "Tier",
		Size = UDim2.fromScale(0.3, 0.2),
		Position = UDim2.fromScale(0.35, 0.5), -- device-check: ignore (rows inside the slot-placed card)
	}, "premium")
	local tierText = label(tierChip, { Name = "Text", Size = UDim2.fromScale(1, 1) })

	local api: any = { card = card }
	local fromId: any = nil
	local function hide()
		card.Visible, fromId = false, nil
		ring.stop()
	end
	for _, b in
		{
			{ name = "Accept", fill = "accent", x = 0.05, yes = true },
			{ name = "Decline", fill = "skyDeep", x = 0.53, yes = false },
		}
	do
		local btn = chip(
			card,
			{
				Name = b.name,
				Size = UDim2.fromScale(0.42, 0.26),
				Position = UDim2.fromScale(b.x, 0.64), -- device-check: ignore (rows inside the slot-placed card)
			},
			b.fill,
			function()
				d.answer(fromId, b.yes)
				hide()
			end
		)
		label(btn, { Name = "Text", Size = UDim2.fromScale(1, 1) }, not b.yes).Text = if b.yes
			then text.accept
			else text.decline
	end

	-- An invite arrived: show it with the inviter's name, their tier and the countdown.
	function api.offer(o: { fromId: number, name: string, rating: number })
		fromId = o.fromId
		title.Text = string.format(text.title, o.name)
		tierText.Text = S.tier(o.rating)
		card.Visible = true
		ring.drain(S.INVITE_TTL)
		d.delay(S.INVITE_TTL, hide) -- the invite lapses with its ring
	end

	api.clear = hide
	return api
end

return TangleInvite
