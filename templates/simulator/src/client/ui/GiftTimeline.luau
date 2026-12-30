--!strict
-- Playtime gifts timeline (#1756): the phone-first pass on the #1564 shelf — one row per gift
-- in unlock order on a rail, each locked row counting down to its minute; the next open row
-- pulses under full motion (Lite gets the static highlight, never the pulse) and a tap claims
-- through ClaimGift, which the server decides. Rows read RetentionGoals.giftRows, in order.
local GiftTimeline = {}

local function make(rbx: any, class: string, props: { [string]: any }, parent: any): any
	local inst = rbx.Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

function GiftTimeline.new(env: any, opts: any)
	local rbx, L, motion, tokens = env.rbx, opts.logic, env.motion, opts.theme.base
	local UDim2, Enum, Vector2 = rbx.UDim2, rbx.Enum, rbx.Vector2
	local function hex(token: string): any
		return rbx.Color3.fromHex(tokens[token] or token)
	end
	local function text(name: string, role: string, size: any, x: number, parent: any): any
		local l = make(rbx, "TextLabel", {
			Name = name,
			Size = size,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, x, 0.5, 0), -- device-check: ignore (slot inside a row)
			BackgroundTransparency = 1,
			FontFace = opts.theme.font(role, rbx.Font, Enum),
			TextSize = opts.theme.size(role, opts.phone),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, parent)
		make(rbx, "UITextSizeConstraint", { MinTextSize = 14 }, l)
		return l
	end
	local root = make(rbx, "Frame", {
		Name = "GiftTimeline",
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, nil)
	root:SetAttribute("OwnArt", true)
	make(rbx, "UIPadding", {
		-- Rows stop short of the Daily body's 6 px scrollbar.
		PaddingRight = rbx.UDim.new(0, 8),
	}, root)
	make(rbx, "UIListLayout", { Padding = rbx.UDim.new(0, 4) }, root)
	make(rbx, "Frame", { -- the canvas-end pad: AutomaticSize counts a real tail everywhere
		Name = "CanvasEnd",
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundTransparency = 1,
		LayoutOrder = 999,
	}, root)
	local amount, status = UDim2.new(0, 64, 0, 22), UDim2.new(0, 96, 0, 18)
	local words = UDim2.new(1, -224, 0, 18)
	local rows: { any }, session: any = {}, nil
	-- One row: a pin on the rail, the amount bold, what it is, then the minute mark
	-- and its countdown (or Claim / Claimed) at the right edge.
	local function row(slot: number): any
		local btn = make(rbx, "TextButton", {
			Name = `Gift{slot}`,
			Text = "",
			AutoButtonColor = false,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 52), -- over the 44 pt touch floor
			LayoutOrder = slot,
		}, root)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, opts.theme.radius.small) }, btn)
		make(rbx, "UISizeConstraint", { MinSize = Vector2.new(44, 44) }, btn)
		local rim = make(rbx, "UIStroke", { Thickness = opts.theme.stroke.hairline }, btn)
		make(rbx, "Frame", { -- this row's share of the rail, spilling into the gap to connect
			Name = "Rail",
			Size = UDim2.new(0, 2, 1, 4),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 18, 0.5, 0), -- device-check: ignore (the rail inside a row)
			BackgroundColor3 = hex("skyDeep"),
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
		}, btn)
		local pin = make(rbx, "Frame", {
			Name = "Dot",
			Size = UDim2.fromOffset(14, 14), -- device-check: ignore (a fixed dot on the rail)
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, 19, 0.5, 0), -- device-check: ignore (on the rail)
			BorderSizePixel = 0,
		}, btn)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, pin)
		local e: any = { btn = btn, rim = rim, pin = pin, state = "locked", asked = false }
		e.big = text("Big", "number", amount, 40, btn)
		e.small = text("Small", "label", words, 110, btn)
		e.foot = text("Foot", "label", status, 0, btn)
		e.foot.AnchorPoint = Vector2.new(1, 0.5)
		e.foot.Position = UDim2.new(1, -10, 0.5, 0) -- device-check: ignore (row's right edge)
		e.foot.TextXAlignment = Enum.TextXAlignment.Right
		opts.tap(btn, function()
			if e.state == "ready" and not e.asked then
				e.asked = true -- one fire per tap; the server answers with a fresh view
				opts.claim(slot)
			end
		end)
		local _ = motion and motion.press and motion.press(btn)
		return e
	end
	local function render()
		local T, first = L.TEXT, nil
		for _, r in L.giftRows(opts.config, session, opts.now(), opts.abbreviate) do
			local e = rows[r.slot] or row(r.slot)
			rows[r.slot] = e
			e.state, e.asked = r.state, false
			local ready, claimed = r.state == "ready", r.state == "claimed"
			e.big.Text, e.small.Text = r.big, r.small
			e.foot.Text = if claimed
				then T.claimed
				elseif ready then T.claim
				else `{string.format(T.minute, r.at)}  ·  {L.clock(r.left)}`
			e.btn.BackgroundColor3 = hex(
				if ready
					then "buy"
					elseif claimed then opts.theme.mix(tokens.buy, tokens.paper, 0.75)
					else "paper"
			)
			local ink = hex(if ready then "chalk" else "ink")
			e.big.TextColor3, e.small.TextColor3, e.foot.TextColor3 = ink, ink, ink
			local color = if ready then "premium" elseif claimed then "buy" else "skyDeep"
			e.rim.Color, e.pin.BackgroundColor3 = hex(color), hex(color)
			first = first or (ready and e)
		end
		-- The claim pulse: a soft scale bump on the claimable row only, once a tick;
		-- Lite or reduced motion keeps the static highlight instead.
		if first and motion and motion.enabled and motion.enabled() then
			motion.scale(first.btn, "pulse")
		end
	end
	local api: any = { root = root, tick = render }
	function api.sync(nextSession: any)
		session = nextSession
		render()
	end
	return api
end

return GiftTimeline
