--!strict
-- ResultCard (#1756 lane U2, #1760): plays a MinigameSession.Result on the mgResult slot —
-- stars pop one at a time (~80 ms hit-stop each), the score counts up, a NEW BEST stamp lands
-- when newBest, rewards fly to the HUD via CoinFly, a level + xp line, an optional friends
-- rank, and Again / Leave fire MinigameAgain / MinigameLeave through deps. Gated motion
-- settles every beat at once. Built once, replayed per result; lane M1 mounts and wires it.
--
--   local card = ResultCard.mount({ rbx, theme, Fit, slot, layer, motion, delay, tap,
--     coinFly, panel, fmt, text, phone, landscape, focus })
--   card.play(result, { again = send, leave = send })
local ResultCard = {}

local COUNT_STEPS, STAR_GAP, FLY_AT = 12, 0.08, 0.9 -- count-up frames, star stagger, fly beat

function ResultCard.mount(d: any)
	local rbx, Theme, motion, text = d.rbx, d.theme, d.motion, d.text
	local t = Theme.base
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2 -- device-check: ignore (inner layout inside the slot-placed card)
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
	-- A TextLabel on `role` (never TextScaled, >=14 on a phone).
	local function label(parent: any, order: number, props: { [string]: any }, role: string?): any
		local l = new("TextLabel", props, parent)
		l.BackgroundTransparency, l.TextColor3 = 1, hex("ink")
		l.TextStrokeTransparency = 1 -- thick dark ink on the paper panel, never white-on-white
		l.FontFace = Theme.font(role or "label", rbx.Font, rbx.Enum)
		l.TextSize = Theme.size(role or "label", d.phone)
		l.LayoutOrder = order
		new("UITextSizeConstraint", { MinTextSize = 14 }, l)
		return l
	end
	-- A labelled tappable chip (accent for the main action, paper for the quiet one).
	local function chip(parent: any, order: number, fill: string): any
		local c = new("TextButton", {
			BackgroundColor3 = hex(fill),
			BorderSizePixel = 0,
			TextColor3 = hex("ink"),
			TextStrokeTransparency = 1,
			FontFace = Theme.font("label", rbx.Font, rbx.Enum),
			TextSize = Theme.size("label", d.phone),
			LayoutOrder = order,
			Size = UDim2.fromScale(0.42, 1),
		}, parent)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, c)
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, c)
		new("UITextSizeConstraint", { MinTextSize = 14 }, c)
		return c
	end
	-- A transparent row `h` px tall, children centred side by side.
	local function row(parent: any, order: number, h: number): any
		local f = new("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, h),
			LayoutOrder = order,
		}, parent)
		new("UIListLayout", {
			FillDirection = rbx.Enum.FillDirection.Horizontal,
			HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
			VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
			Padding = rbx.UDim.new(0, 8),
		}, f)
		return f
	end
	-- A half-width column for the landscape split, holding the same px-packed rows.
	local function col(parent: any, order: number, name: string): any
		local c = new("Frame", {
			Name = name,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0.5, 1),
			LayoutOrder = order,
		}, parent)
		new("UIListLayout", {
			FillDirection = rbx.Enum.FillDirection.Vertical,
			HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
			VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
			Padding = rbx.UDim.new(0, 8),
			SortOrder = rbx.Enum.SortOrder.LayoutOrder,
		}, c)
		return c
	end

	local card, body, close = d.panel(text.title)
	card.Name, card.Visible = "ResultCard", false
	card:SetAttribute("OwnArt", true) -- the panel dress() pass leaves the card's own type alone
	-- TextInk keeps dark text only over a known light fill: the paper face is an ImageLabel
	-- (fillOf nil -> chalk + stroke), so the content sits on an opaque paper sheet.
	body.BackgroundColor3, body.BackgroundTransparency = hex("paper"), 0
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, body)
	d.Fit.apply(card, d.slot)
	card.Parent = d.layer
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Vertical,
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		Padding = rbx.UDim.new(0, 8),
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
	}, body)
	local outcome = label(body, 1, { Name = "Outcome", Size = UDim2.new(1, 0, 0, 32) }, "heading")
	local grade = label(body, 2, { Name = "Grade", Visible = false, Size = UDim2.new(1, 0, 0, 20) })
	local starRow = row(body, 3, 64)
	starRow.Name = "Stars"
	local stars = {}
	local starPx = if d.phone then 44 else 56
	for i = 1, 3 do
		stars[i] = label(starRow, i, {
			Name = `Star{i}`,
			Text = "☆", -- the empty star is an ink outline: a dim gold reads cream-on-cream
			Size = UDim2.fromScale(0.15, 0.9), -- a 0-size label draws nothing in Roblox
		}, "heading")
		stars[i].TextSize = starPx
	end
	local scoreRow = row(body, 4, if d.phone then 48 else 56)
	scoreRow.Name = "ScoreRow"
	local score = label(scoreRow, 1, { Name = "Score", Size = UDim2.fromScale(0.55, 1) }, "number")
	score.TextSize = if d.phone then 36 else 48 -- second-biggest after the stars
	local stamp = label(scoreRow, 2, {
		Name = "NewBest",
		BackgroundColor3 = hex("premium"),
		BackgroundTransparency = 0,
		Text = text.newBest,
		Rotation = -8,
		Visible = false,
		Size = UDim2.fromScale(0.4, 0.72),
	})
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, stamp)
	-- Rewards stack one per full-width line: they must never truncate.
	local rewards = new("Frame", {
		Name = "Rewards",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = rbx.Enum.AutomaticSize.Y,
		LayoutOrder = 5,
	}, body)
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Vertical,
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		Padding = rbx.UDim.new(0, 4),
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
	}, rewards)
	local chips = {}
	for i = 1, 3 do
		chips[i] = label(
			rewards,
			i,
			{ Name = `Reward{i}`, Visible = false, Size = UDim2.new(1, 0, 0, 20) }
		)
	end
	local xp = label(body, 6, { Name = "Xp", Size = UDim2.new(1, 0, 0, 22) })
	local rank = label(body, 7, { Name = "Rank", Visible = false, Size = UDim2.new(1, 0, 0, 20) })
	local buttons = row(body, 8, 56)
	buttons.Name = "Buttons"
	local again = chip(buttons, 1, "accent")
	again.Name = "Again"
	again.Text = text.again
	local leave = chip(buttons, 2, "skyDeep") -- the secondary fill: paper-on-paper was invisible
	leave.Name = "Leave"
	leave.Text = text.leave
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, leave)

	-- Landscape lays the same rows out as two columns: stars + score left, the rest right.
	local split = row(body, 9, 0)
	split.Name, split.Size = "Split", UDim2.fromScale(1, 1)
	local left, right = col(split, 1, "Left"), col(split, 2, "Right")
	local function lay(land: boolean)
		split.Parent = land and body or nil
		if land then
			for i, el in { outcome, grade, starRow, scoreRow } do
				el.Parent, el.LayoutOrder = left, i
			end
			rewards.Parent, xp.Parent, rank.Parent, buttons.Parent = right, right, right, right
			rewards.LayoutOrder, xp.LayoutOrder, rank.LayoutOrder, buttons.LayoutOrder = 1, 2, 3, 4
		else
			for i, el in { outcome, grade, starRow, scoreRow, rewards, xp, rank, buttons } do
				el.Parent, el.LayoutOrder = body, i
			end
		end
	end
	lay(d.landscape == true)
	-- The slot-sized card leaves empty bands; it hugs the packed rows instead
	-- (74 px = the paper panel's header and bottom inset).
	local packed = 32 + 20 + 64 + (if d.phone then 48 else 56) + 68 + 22 + 20 + 56 + 7 * 8
	if d.landscape then
		packed = math.max(32 + 20 + 64 + 48 + 3 * 8, 68 + 22 + 20 + 56 + 3 * 8)
	end
	card.Size = UDim2.new(card.Size.X.Scale, 0, 0, 74 + packed) -- device-check: ignore (hugs the packed px rows inside the slot's scale width)

	local send: any = { again = function() end, leave = function() end }
	local function fold()
		motion.close(card, function()
			card.Visible = false
		end)
	end
	for _, pair in { { again, "again" }, { leave, "leave" }, { close, "leave" } } do
		d.tap(pair[1], function()
			send[pair[2]]()
			fold()
		end)
	end

	local api: any = { root = card }
	function api.play(result: any, intent: any)
		send.again, send.leave = intent.again, intent.leave
		outcome.Text = text[result.outcome] or text.done
		grade.Visible = result.grade ~= nil -- a game's grade line (the dive's flare grade)
		if result.grade then
			grade.Text = result.grade
		end
		stamp.Visible = result.newBest == true
		score.Text = d.fmt(0)
		xp.Text = string.format(text.xp, result.level or 1, d.fmt(result.xp or 0))
		rank.Visible = result.rank ~= nil
		if result.rank then
			rank.Text = string.format(text.rank, result.rank)
		end
		for i, c in chips do
			local r = (result.rewards or {})[i]
			c.Visible = r ~= nil
			if r then
				c.Text =
					string.format(text.reward, d.fmt(r.amount or 1), r.currency or r.item or "")
			end
		end
		card.Visible = true
		motion.open(card)
		if d.focus then -- a pad lands on Again; the card sits outside the menu roots
			d.focus(again)
		end
		for i = 1, 3 do
			local lit = i <= (result.stars or 0)
			local function pop()
				stars[i].Text = lit and "★" or "☆"
				stars[i].TextColor3 = if lit then hex("premium") else hex("ink")
				stars[i].TextTransparency = 0
				if lit then
					motion.scale(stars[i], "pulse")
				end
			end
			if lit and motion.enabled() then
				d.delay(STAR_GAP * i, pop)
			else
				pop()
			end
		end
		local target, i = result.score or 0, 0
		local function tick()
			i += 1
			score.Text = d.fmt(math.floor(target * i / COUNT_STEPS + 0.5))
			if i < COUNT_STEPS then
				d.delay(0.045, tick)
			end
		end
		local function fly()
			for _, r in result.rewards or {} do
				if d.coinFly and r.currency and (r.amount or 0) > 0 then
					d.coinFly.gain(r.currency, r.amount)
				end
			end
		end
		if motion.enabled() then
			tick()
			d.delay(FLY_AT, fly)
		else
			score.Text = d.fmt(target)
			fly()
		end
	end
	return api
end

return ResultCard
