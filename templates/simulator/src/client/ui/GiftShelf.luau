--!strict
-- Playtime gift shelf (#1564): 4x3 grid of the 12 playtime gifts inside the Daily card, each a
-- card with the amount big, what it is small, and a bar filling toward ready (Persia, 12-27).
-- Reads shared/RetentionGoals.giftRows; tapping a ready slot fires ClaimGift (server-authoritative).
local GiftShelf = {}

GiftShelf.CELL = 86 -- px: a gift card's height

local function make(rbx: any, class: string, props: { [string]: any }, parent: any): any
	local inst = rbx.Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

function GiftShelf.new(env: any, opts: any)
	local rbx, L, tokens = env.rbx, opts.logic, opts.theme.base
	local UDim2, Enum, Vector2 = rbx.UDim2, rbx.Enum, rbx.Vector2
	local headingFont = opts.theme.font("heading", rbx.Font, Enum)
	local root = make(rbx, "Frame", {
		Name = "GiftShelf",
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, nil)
	root:SetAttribute("OwnArt", true)
	make(
		rbx,
		"UIListLayout",
		{ Padding = rbx.UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder },
		root
	)
	local title = make(rbx, "TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 1,
		FontFace = headingFont,
		TextSize = opts.theme.size("heading", opts.phone),
		TextColor3 = rbx.Color3.fromHex(tokens.ink),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = L.TEXT.giftsTitle,
		LayoutOrder = 1,
	}, root)
	make(rbx, "UITextSizeConstraint", { MinTextSize = 14 }, title)
	local grid = make(rbx, "Frame", {
		Name = "Grid",
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
	}, root)
	make(rbx, "UIGridLayout", {
		CellSize = UDim2.new(0.25, -5, 0, GiftShelf.CELL),
		CellPadding = UDim2.fromOffset(6, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	local function hex(token: string): any
		return rbx.Color3.fromHex(tokens[token] or token)
	end
	local function text(name: string, role: string, h: number, parent: any): any
		return make(rbx, "TextLabel", {
			Name = name,
			Size = UDim2.new(1, 0, 0, h),
			BackgroundTransparency = 1,
			FontFace = opts.theme.font(role, rbx.Font, Enum),
			TextSize = if role == "number" then 24 else 14,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, parent)
	end
	local cells: { any } = {}
	local session: any = nil
	-- One card: the amount big, what it is under it, a bar filling toward ready, and at the
	-- foot the minute mark and countdown (or Claim).
	local function cell(slot: number): any
		local btn = make(rbx, "TextButton", {
			Name = `Gift{slot}`,
			Text = "",
			AutoButtonColor = false,
			BorderSizePixel = 0,
			LayoutOrder = slot,
		}, grid)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, opts.theme.radius.small) }, btn)
		local rim = make(rbx, "UIStroke", { Thickness = 2 }, btn)
		make(rbx, "UISizeConstraint", { MinSize = Vector2.new(44, 44) }, btn)
		local pad = rbx.UDim.new(0, 6)
		make(
			rbx,
			"UIPadding",
			{ PaddingTop = pad, PaddingBottom = pad, PaddingLeft = pad, PaddingRight = pad },
			btn
		)
		make(rbx, "UIListLayout", {
			Padding = rbx.UDim.new(0, 3),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}, btn)
		local entry: any = { btn = btn, rim = rim, state = "locked", asked = false }
		entry.big, entry.small = text("Big", "number", 26, btn), text("Small", "label", 16, btn)
		entry.small.LayoutOrder = 1
		local track = make(
			rbx,
			"Frame",
			{ Name = "Track", Size = UDim2.new(1, -8, 0, 6), BorderSizePixel = 0, LayoutOrder = 2 },
			btn
		)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, track)
		entry.track = track
		entry.fill = make(rbx, "Frame", { Name = "Fill", BorderSizePixel = 0 }, track)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, entry.fill)
		entry.foot = text("Foot", "label", 16, btn)
		entry.foot.LayoutOrder = 3
		opts.tap(btn, function()
			if entry.state == "ready" and not entry.asked then
				entry.asked = true
				opts.claim(slot)
			end
		end)
		if env.motion and env.motion.press then
			env.motion.press(btn)
		end
		return entry
	end
	local function render()
		local T = L.TEXT
		for _, row in L.giftRows(opts.config, session, opts.now(), opts.abbreviate) do
			local c = cells[row.slot] or cell(row.slot)
			cells[row.slot] = c
			local was = c.state
			c.state, c.asked = row.state, false
			local ready, claimed = row.state == "ready", row.state == "claimed"
			c.big.Text, c.small.Text = row.big, row.small
			c.foot.Text = if claimed
				then T.claimed
				elseif ready then T.claim
				else `{string.format(T.minute, row.at)}  ·  {L.clock(row.left)}`
			local card = if ready
				then "buy"
				elseif claimed then opts.theme.mix(tokens.buy, tokens.paper, 0.75)
				else "paper"
			c.btn.BackgroundColor3 = hex(card)
			local ink = hex(if ready then "chalk" else "ink")
			c.big.TextColor3, c.small.TextColor3, c.foot.TextColor3 = ink, ink, ink
			c.rim.Color = hex(if ready then "premium" elseif claimed then "buy" else "skyDeep")
			c.track.Visible = not claimed
			c.track.BackgroundColor3 =
				hex(if ready then "premium" else opts.theme.mix(tokens.paper, tokens.skyDeep, 0.25))
			local total = math.max(1, row.at * 60)
			local share = if ready then 1 else 1 - math.clamp(row.left / total, 0, 1)
			c.fill.Size = UDim2.fromScale(share, 1)
			c.fill.BackgroundColor3 = hex(if ready then "premium" else "skyDeep")
			if was ~= "ready" and ready and env.motion and env.motion.scale then
				env.motion.scale(c.btn, "pulse")
			end
		end
	end
	return {
		root = root,
		sync = function(nextSession: any)
			session = nextSession
			render()
		end,
		tick = render,
	}
end

return GiftShelf
