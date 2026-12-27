--!strict
-- Playtime gift shelf (#1564): 4x3 grid of the 12 playtime gifts inside the Daily card.
-- Reads shared/RetentionGoals.giftRows; tapping a ready slot fires ClaimGift (server-authoritative).
local GiftShelf = {}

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
	local UDim2, Enum = rbx.UDim2, rbx.Enum
	local headingFont = opts.theme.font("heading", rbx.Font, Enum)
	local labelFont = opts.theme.font("label", rbx.Font, Enum)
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
		CellSize = UDim2.new(0.25, -4, 0, 56),
		CellPadding = UDim2.fromOffset(4, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	local cells: { any } = {}
	local session: any = nil
	local function cell(slot: number): any
		local btn = make(rbx, "TextButton", {
			Name = `Gift{slot}`,
			AutoButtonColor = false,
			BorderSizePixel = 0,
			FontFace = labelFont,
			TextSize = opts.theme.size("label", opts.phone),
			TextWrapped = true,
			LayoutOrder = slot,
		}, grid)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 8) }, btn)
		local rim =
			make(rbx, "UIStroke", { Thickness = 2, Color = rbx.Color3.fromHex(tokens.kraft) }, btn)
		make(rbx, "UITextSizeConstraint", { MinTextSize = 14 }, btn)
		local entry = { btn = btn, rim = rim, state = "locked", asked = false }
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
			local foot = if row.state == "claimed"
				then T.claimed
				elseif row.state == "ready" then T.claim
				else L.clock(row.left)
			c.btn.Text = table.concat({ string.format(T.minute, row.at), row.text, foot }, "\n")
			local fill = if row.state == "ready"
				then tokens.buy
				elseif row.state == "claimed" then tokens.kraft
				else tokens.paper
			c.btn.BackgroundColor3 = rbx.Color3.fromHex(fill)
			c.btn.TextColor3 =
				rbx.Color3.fromHex(if row.state == "ready" then tokens.paper else tokens.ink)
			c.rim.Color =
				rbx.Color3.fromHex(if row.state == "ready" then tokens.premium else tokens.kraft)
			if was ~= "ready" and row.state == "ready" and env.motion and env.motion.scale then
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
